"""Offline tests for the /assistant LLM client (OpenAI and Gemini-compatible).

No network: the MCP client is faked and the LLM endpoint is an httpx
MockTransport behind the real OpenAI SDK, so request/response serialisation,
retries and error classes are exercised exactly as in production.
"""

import json
from contextlib import asynccontextmanager
from types import SimpleNamespace

import httpx
import openai
import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient

from app.config import get_settings
from app.main import create_app

agent = pytest.importorskip("app.routes.agent")

GEMINI_URL = "https://generativelanguage.googleapis.com/v1beta/openai/"
TOKEN = "Bearer tok-student-a-test"
FAKE_KEY = "test-key-not-real"

CREATE_REPORT_SCHEMA = {
    "properties": {
        "title": {"title": "Title", "type": "string"},
        "item_date": {"format": "date", "title": "Item Date", "type": "string"},
        "report_type": {"enum": ["lost", "found"], "title": "Report Type", "type": "string"},
        "contact_note": {
            "anyOf": [{"type": "string"}, {"type": "null"}],
            "default": None,
            "title": "Contact Note",
        },
    },
    "required": ["title", "item_date", "report_type"],
    "title": "create_reportArguments",
    "type": "object",
}

MCP_TOOLS = [
    SimpleNamespace(
        name="search_reports",
        description="Search lost and found reports by keyword.",
        inputSchema={
            "properties": {"keyword": {"title": "Keyword", "type": "string"}},
            "required": ["keyword"],
            "title": "search_reportsArguments",
            "type": "object",
        },
    ),
    SimpleNamespace(
        name="create_report",
        description="Create a new lost or found report.",
        inputSchema=CREATE_REPORT_SCHEMA,
    ),
]

SEARCH_RESULT = [
    {
        "id": 7,
        "title": "Blue umbrella",
        "item_date": "2026-12-19",
        "contact_note": "Call 010 1234 5678 or test.student@example.com",
        "status": "open",
    }
]


# ---------------------------------------------------------------- unit tests


def test_gemini_schema_keeps_property_names_and_drops_unsupported_keywords():
    out = agent._gemini_schema(CREATE_REPORT_SCHEMA)

    assert set(out["properties"]) == {"title", "item_date", "report_type", "contact_note"}
    assert "title" not in out  # schema metadata removed
    assert out["properties"]["title"] == {"type": "string"}  # property kept
    assert out["properties"]["contact_note"] == {"type": "string"}  # Optional -> str
    item_date = out["properties"]["item_date"]
    assert "format" not in item_date and "YYYY-MM-DD" in item_date["description"]
    assert out["properties"]["report_type"]["enum"] == ["lost", "found"]
    assert out["required"] == ["title", "item_date", "report_type"]
    assert "default" not in json.dumps(out)


def test_base_url_validation():
    assert agent._resolve_base_url("") is None
    assert agent._resolve_base_url("  ") is None
    assert agent._resolve_base_url(GEMINI_URL) == GEMINI_URL
    assert agent._resolve_base_url("http://localhost:9999/v1") == "http://localhost:9999/v1"
    for bad in ("http://generativelanguage.googleapis.com/v1beta/openai/", "ftp://x", "nonsense"):
        with pytest.raises(HTTPException) as info:
            agent._resolve_base_url(bad)
        assert info.value.status_code == 503
    assert agent._is_gemini(GEMINI_URL)
    assert not agent._is_gemini(None)
    assert not agent._is_gemini("https://api.openai.com/v1")


def test_redaction_removes_contacts_but_keeps_dates_and_ids():
    out = json.loads(agent._redact_tool_output(json.dumps(SEARCH_RESULT)))
    assert out[0]["contact_note"] == "[REDACTED]"
    assert out[0]["item_date"] == "2026-12-19"
    assert out[0]["id"] == 7

    text = agent._redact_tool_output("TOOL_ERROR: reach me at a.b@example.org or +20 100 123 4567")
    assert text.startswith("TOOL_ERROR: ")
    assert "example.org" not in text and "4567" not in text
    assert agent._redact_tool_output("created 2026-12-19T01:39:40") == "created 2026-12-19T01:39:40"


def test_assistant_turn_preserves_gemini_thought_signature_and_fills_ids():
    message = openai.types.chat.ChatCompletionMessage.model_validate(
        {
            "role": "assistant",
            "content": None,
            "tool_calls": [
                {
                    "id": "",
                    "type": "function",
                    "function": {"name": "search_reports", "arguments": '{"keyword":"umbrella"}'},
                    "extra_content": {"google": {"thought_signature": "SIG123"}},
                }
            ],
        }
    )
    turn = agent._assistant_turn(message, ["call_1"])
    assert "content" not in turn
    assert turn["tool_calls"][0]["id"] == "call_1"
    assert turn["tool_calls"][0]["extra_content"] == {"google": {"thought_signature": "SIG123"}}


def _status_error(cls, status, body, headers=None):
    request = httpx.Request("POST", GEMINI_URL + "chat/completions")
    response = httpx.Response(status, json=body, headers=headers or {}, request=request)
    return cls(message=json.dumps(body), response=response, body=body)


def test_llm_error_mapping_including_nested_groups():
    rate = _status_error(openai.RateLimitError, 429, {"error": {"code": 429}}, {"retry-after": "17"})
    mapped = agent._llm_http_exception(list(agent._get_nested_exceptions(ExceptionGroup("g", [rate]))))
    assert mapped.status_code == 429 and mapped.headers == {"Retry-After": "17"}

    bad_key = _status_error(openai.BadRequestError, 400, {"error": {"message": "API key not valid. Please pass a valid API key."}})
    assert agent._llm_http_exception([bad_key]).detail == "LLM provider rejected the API key."

    bad_req = _status_error(openai.BadRequestError, 400, {"error": {"message": "Invalid JSON payload"}})
    assert "function calling" in agent._llm_http_exception([bad_req]).detail

    denied = _status_error(openai.PermissionDeniedError, 403, {"error": {"message": "denied"}})
    assert agent._llm_http_exception([denied]).status_code == 502

    missing = _status_error(openai.NotFoundError, 404, {"error": {"message": "models/x is not found"}})
    assert "LLM_MODEL" in agent._llm_http_exception([missing]).detail

    timeout = openai.APITimeoutError(request=httpx.Request("POST", GEMINI_URL))
    assert agent._llm_http_exception([timeout]).status_code == 504

    assert agent._llm_http_exception([ValueError("x")]) is None


# ---------------------------------------------------------- endpoint tests


class FakeSession:
    calls: list = []

    def __init__(self, *_args):
        pass

    async def __aenter__(self):
        return self

    async def __aexit__(self, *_exc):
        return False

    async def initialize(self):
        return None

    async def list_tools(self):
        return SimpleNamespace(tools=MCP_TOOLS)

    async def call_tool(self, name, arguments):
        FakeSession.calls.append((name, arguments))
        return SimpleNamespace(
            content=[SimpleNamespace(text=json.dumps(SEARCH_RESULT))],
            isError=False,
        )


GUEST_TOKEN = "tok-readonly-guest-test"
SEEN_HEADERS: list = []


@asynccontextmanager
async def fake_streamable(url, headers, **_kwargs):
    assert headers in ({"Authorization": TOKEN}, {"Authorization": f"Bearer {GUEST_TOKEN}"})
    SEEN_HEADERS.append(headers)
    yield (None, None, lambda: None)


def _completion(message, finish="stop"):
    return {
        "id": "x",
        "object": "chat.completion",
        "created": 0,
        "model": "m",
        "choices": [{"index": 0, "message": message, "finish_reason": finish}],
    }


class LLMStub:
    """Mock OpenAI-compatible endpoint, scripted one response per request."""

    def __init__(self, responses):
        self.responses = list(responses)
        self.requests = []

    def handler(self, request: httpx.Request) -> httpx.Response:
        self.requests.append((request, json.loads(request.content)))
        status, body, headers = self.responses.pop(0)
        return httpx.Response(status, json=body, headers=headers)


@pytest.fixture
def chat(monkeypatch):
    """Return (make_client, stub_holder) with MCP faked and the LLM mocked."""
    holder = {}

    real_client = agent.AsyncOpenAI

    def client_factory(**kwargs):
        holder["kwargs"] = kwargs
        transport = httpx.MockTransport(holder["stub"].handler)
        return real_client(http_client=httpx.AsyncClient(transport=transport), **kwargs)

    monkeypatch.setattr(agent, "AsyncOpenAI", client_factory)
    monkeypatch.setattr(agent, "streamablehttp_client", fake_streamable)
    monkeypatch.setattr(agent, "ClientSession", FakeSession)
    FakeSession.calls = []

    def make(stub, **env):
        holder["stub"] = stub
        base = {"MCP_ENABLED": "true", "LLM_API_KEY": FAKE_KEY, "LLM_MODEL": "gemini-3.6-flash",
                "LLM_BASE_URL": "", "LLM_MAX_RETRIES": "0", "API_TOKENS_JSON": "{}"}
        base.update(env)
        for key, value in base.items():
            monkeypatch.setenv(key, value)
        get_settings.cache_clear()
        return TestClient(create_app())

    yield make, holder
    get_settings.cache_clear()


TOOL_CALL_TURN = {
    "role": "assistant",
    "content": None,
    "tool_calls": [
        {
            "id": "",  # Gemini may omit IDs
            "type": "function",
            "function": {"name": "search_reports", "arguments": '{"keyword": "umbrella"}'},
            "extra_content": {"google": {"thought_signature": "SIG-abc"}},
        }
    ],
}


def test_gemini_multi_step_chat(chat):
    make, holder = chat
    stub = LLMStub([
        (200, _completion(TOOL_CALL_TURN, "tool_calls"), {}),
        (200, _completion({"role": "assistant", "content": "Report 7 matches."}), {}),
    ])
    client = make(stub, LLM_BASE_URL=GEMINI_URL)

    response = client.post("/assistant/chat", json={"message": "find my umbrella"},
                           headers={"Authorization": TOKEN})

    assert response.status_code == 200, response.text
    data = response.json()
    assert data["reply"] == "Report 7 matches."
    assert data["trace"][0]["tool"] == "search_reports"
    assert data["trace"][0]["status"] == "success"
    assert FakeSession.calls == [("search_reports", {"keyword": "umbrella"})]

    assert holder["kwargs"]["base_url"] == GEMINI_URL
    first_req, first = stub.requests[0]
    assert first_req.url.host == "generativelanguage.googleapis.com"
    assert first_req.url.path == "/v1beta/openai/chat/completions"
    assert first_req.headers["authorization"] == f"Bearer {FAKE_KEY}"
    assert "parallel_tool_calls" not in first
    create = next(t for t in first["tools"] if t["function"]["name"] == "create_report")
    assert "\"format\"" not in json.dumps(create) and "anyOf" not in json.dumps(create)

    _, second = stub.requests[1]
    replay = second["messages"][2]
    assert replay["tool_calls"][0]["extra_content"]["google"]["thought_signature"] == "SIG-abc"
    call_id = replay["tool_calls"][0]["id"]
    assert call_id
    tool_msg = second["messages"][3]
    assert tool_msg["role"] == "tool" and tool_msg["tool_call_id"] == call_id
    assert "example.com" not in tool_msg["content"] and "5678" not in tool_msg["content"]
    assert "UNTRUSTED TOOL OUTPUT" in tool_msg["content"]


def test_openai_default_path_unchanged(chat):
    make, holder = chat
    turn = json.loads(json.dumps(TOOL_CALL_TURN))
    turn["tool_calls"][0]["id"] = "call_abc"
    del turn["tool_calls"][0]["extra_content"]
    stub = LLMStub([
        (200, _completion(turn, "tool_calls"), {}),
        (200, _completion({"role": "assistant", "content": "Done."}), {}),
    ])
    client = make(stub, LLM_MODEL="gpt-4o-mini")

    response = client.post("/assistant/chat", json={"message": "hi"}, headers={"Authorization": TOKEN})

    assert response.status_code == 200, response.text
    assert holder["kwargs"]["base_url"] is None
    req, first = stub.requests[0]
    assert req.url.host == "api.openai.com"
    assert first["parallel_tool_calls"] is False
    create = next(t for t in first["tools"] if t["function"]["name"] == "create_report")
    assert create["function"]["parameters"] == CREATE_REPORT_SCHEMA
    assert stub.requests[1][1]["messages"][3]["tool_call_id"] == "call_abc"


def test_gemini_rate_limit_returns_429_with_retry_after(chat):
    make, _ = chat
    body = {"error": {"code": 429, "message": "Resource has been exhausted (e.g. check quota).",
                      "status": "RESOURCE_EXHAUSTED"}}
    stub = LLMStub([(429, body, {"retry-after": "30"})])
    client = make(stub, LLM_BASE_URL=GEMINI_URL)

    response = client.post("/assistant/chat", json={"message": "hi"}, headers={"Authorization": TOKEN})

    assert response.status_code == 429
    assert response.headers["retry-after"] == "30"
    assert "rate limit" in response.json()["detail"]
    assert FAKE_KEY not in response.text


def test_rate_limit_is_retried_by_sdk_before_failing(chat, monkeypatch):
    make, _ = chat
    body = {"error": {"code": 429, "status": "RESOURCE_EXHAUSTED"}}
    stub = LLMStub([
        (429, body, {"retry-after": "0"}),
        (200, _completion({"role": "assistant", "content": "ok after retry"}), {}),
    ])
    client = make(stub, LLM_BASE_URL=GEMINI_URL, LLM_MAX_RETRIES="1")

    response = client.post("/assistant/chat", json={"message": "hi"}, headers={"Authorization": TOKEN})

    assert response.status_code == 200, response.text
    assert response.json()["reply"] == "ok after retry"
    assert len(stub.requests) == 2


def test_gemini_invalid_key_is_reported_without_leaking(chat):
    make, _ = chat
    body = [{"error": {"code": 400, "message": "API key not valid. Please pass a valid API key.",
                       "status": "INVALID_ARGUMENT"}}]
    stub = LLMStub([(400, body, {})])
    client = make(stub, LLM_BASE_URL=GEMINI_URL)

    response = client.post("/assistant/chat", json={"message": "hi"}, headers={"Authorization": TOKEN})

    assert response.status_code == 502
    assert response.json()["detail"] == "LLM provider rejected the API key."
    assert FAKE_KEY not in response.text


def test_insecure_base_url_rejected_before_any_call(chat):
    make, _ = chat
    stub = LLMStub([])
    client = make(stub, LLM_BASE_URL="http://generativelanguage.googleapis.com/v1beta/openai/")

    response = client.post("/assistant/chat", json={"message": "hi"}, headers={"Authorization": TOKEN})

    assert response.status_code == 503
    assert stub.requests == []


def test_missing_llm_config_returns_503(chat):
    make, _ = chat
    client = make(LLMStub([]), LLM_API_KEY="", LLM_MODEL="")
    response = client.post("/assistant/chat", json={"message": "hi"}, headers={"Authorization": TOKEN})
    assert response.status_code == 503


def test_mcp_disabled_needs_no_llm_configuration(monkeypatch):
    for key in ("LLM_API_KEY", "LLM_MODEL", "LLM_BASE_URL", "API_TOKENS_JSON"):
        monkeypatch.delenv(key, raising=False)
    monkeypatch.setenv("MCP_ENABLED", "false")
    get_settings.cache_clear()
    try:
        app = create_app()
    finally:
        get_settings.cache_clear()

    paths = {route.path for route in app.routes}
    assert "/health" in paths
    assert not any(path.startswith("/assistant") for path in paths)
    assert not any(path.startswith("/api/v1") for path in paths)
    response = TestClient(app).post("/assistant/chat", json={"message": "hi"})
    assert response.status_code == 404


# ------------------------------------------- latency, deadline and retries


def _final(text="Done."):
    return (200, _completion({"role": "assistant", "content": text}), {})


def _tool_turn(keyword="umbrella", signature="SIG-abc"):
    turn = json.loads(json.dumps(TOOL_CALL_TURN))
    turn["tool_calls"][0]["function"]["arguments"] = json.dumps({"keyword": keyword})
    turn["tool_calls"][0]["extra_content"]["google"]["thought_signature"] = signature
    return (200, _completion(turn, "tool_calls"), {})


def _post(client, message="find my umbrella"):
    return client.post("/assistant/chat", json={"message": message},
                       headers={"Authorization": TOKEN})


def test_gemini_sends_low_reasoning_effort_by_default(chat):
    make, _ = chat
    stub = LLMStub([_final()])
    assert _post(make(stub, LLM_BASE_URL=GEMINI_URL)).status_code == 200
    assert stub.requests[0][1]["reasoning_effort"] == "low"


def test_reasoning_effort_override_and_default_keyword(chat):
    make, _ = chat
    stub = LLMStub([_final()])
    assert _post(make(stub, LLM_BASE_URL=GEMINI_URL, LLM_REASONING_EFFORT="medium")).status_code == 200
    assert stub.requests[0][1]["reasoning_effort"] == "medium"

    stub = LLMStub([_final()])
    assert _post(make(stub, LLM_BASE_URL=GEMINI_URL, LLM_REASONING_EFFORT="default")).status_code == 200
    assert "reasoning_effort" not in stub.requests[0][1]

    stub = LLMStub([])
    response = _post(make(stub, LLM_BASE_URL=GEMINI_URL, LLM_REASONING_EFFORT="turbo"))
    assert response.status_code == 503 and stub.requests == []


def test_openai_gets_no_reasoning_effort_unless_configured(chat):
    make, _ = chat
    stub = LLMStub([_final()])
    assert _post(make(stub, LLM_MODEL="gpt-4o-mini")).status_code == 200
    assert "reasoning_effort" not in stub.requests[0][1]
    assert stub.requests[0][1]["parallel_tool_calls"] is False


def test_response_includes_timings_per_step(chat):
    make, _ = chat
    stub = LLMStub([_tool_turn(), _final("Report 7.")])
    data = _post(make(stub, LLM_BASE_URL=GEMINI_URL)).json()
    assert len(data["timing"]["llm_ms"]) == 2
    assert data["timing"]["total_ms"] >= 0 and "tool_ms" in data["timing"]
    assert isinstance(data["trace"][0]["duration_ms"], int)


def test_timing_logs_contain_no_secrets_or_personal_data(chat, caplog):
    make, _ = chat
    stub = LLMStub([_tool_turn(), _final("Report 7.")])
    with caplog.at_level("INFO", logger="uvicorn.error.assistant"):
        assert _post(make(stub, LLM_BASE_URL=GEMINI_URL), "find my umbrella").status_code == 200

    text = "\n".join(r.getMessage() for r in caplog.records if r.name == "uvicorn.error.assistant")
    assert "assistant llm round=1" in text and "assistant llm round=2" in text
    assert "assistant tool name=search_reports status=success duration_ms=" in text
    assert "assistant request mode=token status=200" in text and "reasoning_effort=low" in text
    for secret in (FAKE_KEY, "tok-student-a-test", "umbrella", "example.com", "5678", "SIG-abc"):
        assert secret not in text


def test_duplicate_tool_call_is_not_sent_to_mcp_twice(chat):
    make, _ = chat
    stub = LLMStub([_tool_turn(signature="S1"), _tool_turn(signature="S2"), _final("Report 7.")])
    response = _post(make(stub, LLM_BASE_URL=GEMINI_URL))

    assert response.status_code == 200, response.text
    assert FakeSession.calls == [("search_reports", {"keyword": "umbrella"})]
    trace = response.json()["trace"]
    assert [t["status"] for t in trace] == ["success", "skipped"]
    third = stub.requests[2][1]["messages"]
    assert "DUPLICATE CALL" in third[-1]["content"]
    # Both thought signatures are still replayed.
    signatures = [m["tool_calls"][0]["extra_content"]["google"]["thought_signature"]
                  for m in third if m.get("tool_calls")]
    assert signatures == ["S1", "S2"]


def test_timeout_is_not_retried(chat):
    make, _ = chat
    attempts = []

    def handler(request):
        attempts.append(1)
        raise httpx.ReadTimeout("slow", request=request)

    stub = LLMStub([])
    stub.handler = handler
    response = _post(make(stub, LLM_BASE_URL=GEMINI_URL, LLM_MAX_RETRIES="3"))

    assert response.status_code == 504
    assert len(attempts) == 1


def test_rate_limit_not_retried_when_wait_exceeds_deadline(chat):
    make, _ = chat
    body = {"error": {"code": 429, "status": "RESOURCE_EXHAUSTED"}}
    stub = LLMStub([(429, body, {"retry-after": "60"}), _final()])
    response = _post(make(stub, LLM_BASE_URL=GEMINI_URL, LLM_MAX_RETRIES="2",
                          ASSISTANT_DEADLINE_SECONDS="45"))
    assert response.status_code == 429
    assert response.headers["retry-after"] == "60"
    assert len(stub.requests) == 1


def test_overall_deadline_returns_504_with_completed_steps(chat):
    import asyncio

    make, _ = chat
    scripted = [_tool_turn()]
    count = []

    async def handler(request):
        count.append(1)
        if scripted:
            status, body, headers = scripted.pop(0)
            return httpx.Response(status, json=body, headers=headers)
        await asyncio.sleep(10)  # second Gemini call hangs
        return httpx.Response(200, json=_completion({"role": "assistant", "content": "late"}))

    stub = LLMStub([])
    stub.handler = handler
    response = _post(make(stub, LLM_BASE_URL=GEMINI_URL, ASSISTANT_DEADLINE_SECONDS="1.5"))

    assert response.status_code == 504
    data = response.json()
    assert "did not finish within 1 seconds" in data["detail"]
    assert data["trace"][0]["tool"] == "search_reports"
    assert data["trace"][0]["status"] == "success"
    assert len(count) == 2
    assert data["timing"]["total_ms"] < 5000


# ------------------------------------------------ provider outage / fallback

OVERLOADED = (500, {"error": {"code": 500, "message": "Internal error", "status": "INTERNAL"}}, {})
UNAVAILABLE = (503, {"error": {"code": 503, "message": "The model is overloaded.", "status": "UNAVAILABLE"}}, {})


def test_provider_5xx_returns_503_with_browse_fallback(chat):
    make, _ = chat
    stub = LLMStub([OVERLOADED])
    response = _post(make(stub, LLM_BASE_URL=GEMINI_URL), "Where is my blue umbrella?")

    assert response.status_code == 503
    data = response.json()
    assert "temporarily unavailable" in data["detail"]
    assert data["fallback"] == {"label": "Search reports for \u201cumbrella\u201d", "url": "/?q=umbrella"}
    assert FAKE_KEY not in response.text


def test_fallback_model_used_when_primary_overloaded(chat, caplog):
    make, _ = chat
    stub = LLMStub([UNAVAILABLE, _tool_turn(), _final("Report 7.")])
    with caplog.at_level("INFO", logger="uvicorn.error.assistant"):
        response = _post(make(stub, LLM_BASE_URL=GEMINI_URL, LLM_MODEL="gemini-3.8-flash",
                              LLM_FALLBACK_MODELS="gemini-3.5-flash-lite"))

    assert response.status_code == 200, response.text
    assert [body["model"] for _, body in stub.requests] == [
        "gemini-3.8-flash", "gemini-3.5-flash-lite", "gemini-3.5-flash-lite"]
    assert len(stub.requests) == 3  # primary not retried before falling back
    text = "\n".join(r.getMessage() for r in caplog.records)
    assert "fallback reason=InternalServerError next_model=gemini-3.5-flash-lite" in text
    assert "fallback_used=True" in text


def test_fallback_model_used_on_primary_timeout_and_rate_limit(chat):
    make, _ = chat
    seen = []

    def handler(request):
        body = json.loads(request.content)
        seen.append(body["model"])
        if body["model"] == "primary":
            raise httpx.ReadTimeout("slow", request=request)
        return httpx.Response(200, json=_completion({"role": "assistant", "content": "ok"}))

    stub = LLMStub([])
    stub.handler = handler
    response = _post(make(stub, LLM_BASE_URL=GEMINI_URL, LLM_MODEL="primary", LLM_FALLBACK_MODELS="backup"))
    assert response.status_code == 200 and seen == ["primary", "backup"]

    quota = (429, {"error": {"code": 429, "status": "RESOURCE_EXHAUSTED"}}, {"retry-after": "1"})
    stub = LLMStub([quota, _final("ok")])
    response = _post(make(stub, LLM_BASE_URL=GEMINI_URL, LLM_MODEL="primary", LLM_FALLBACK_MODELS="backup"))
    assert response.status_code == 200
    assert [b["model"] for _, b in stub.requests] == ["primary", "backup"]


def test_no_model_switch_after_a_tool_has_run(chat):
    make, _ = chat
    stub = LLMStub([_tool_turn(), OVERLOADED])
    response = _post(make(stub, LLM_BASE_URL=GEMINI_URL, LLM_MODEL="primary", LLM_FALLBACK_MODELS="backup"))

    assert response.status_code == 503
    assert [b["model"] for _, b in stub.requests] == ["primary", "primary"]
    data = response.json()
    assert "fallback" not in data  # a tool already ran: plain error with the trace
    assert data["detail"].startswith("The AI provider is temporarily unavailable")


def test_bad_key_is_not_a_fallback_case(chat):
    make, _ = chat
    bad_key = (400, [{"error": {"code": 400, "message": "Please pass a valid API key"}}], {})
    stub = LLMStub([bad_key])
    response = _post(make(stub, LLM_BASE_URL=GEMINI_URL, LLM_MODEL="primary", LLM_FALLBACK_MODELS="backup"))
    assert response.status_code == 502
    assert len(stub.requests) == 1


def test_browse_fallback_keyword_extraction():
    assert agent._browse_fallback("find my LAPTOP charger please")["url"] == "/?q=charger"
    assert agent._browse_fallback("help?") == {"label": "Browse all open reports", "url": "/"}
    assert agent._browse_fallback("<script>x</script> wallet")["url"] == "/?q=script"


# ----------------------------------------- model list / per-model reasoning


def test_model_list_is_ordered_and_deduplicated():
    settings = SimpleNamespace(llm_model=" a ", llm_fallback_models="b, a,,c ,b")
    assert agent._model_list(settings) == ["a", "b", "c"]


def test_reasoning_effort_per_model_family():
    assert agent._reasoning_effort("", True, "gemini-3.5-flash-lite") == "low"
    assert agent._reasoning_effort("", True, "gemini-2.5-flash") == "none"
    assert agent._reasoning_effort("", True, "gemma-4") is None
    assert agent._reasoning_effort("", False, "gpt-4o-mini") is None
    assert agent._reasoning_effort("high", True, "gemini-2.5-flash") == "high"


def test_failover_chain_uses_each_models_reasoning_setting(chat):
    make, _ = chat
    stub = LLMStub([OVERLOADED, UNAVAILABLE, _final("ok")])
    response = _post(make(stub, LLM_BASE_URL=GEMINI_URL, LLM_MODEL="gemini-3.8-flash",
                          LLM_FALLBACK_MODELS="gemini-3.5-flash-lite,gemini-2.5-flash"))
    assert response.status_code == 200, response.text
    sent = [(b["model"], b.get("reasoning_effort")) for _, b in stub.requests]
    assert sent == [("gemini-3.8-flash", "low"), ("gemini-3.5-flash-lite", "low"),
                    ("gemini-2.5-flash", "none")]
    for _, body in stub.requests:
        assert "frequency_penalty" not in body and "presence_penalty" not in body


def test_all_models_failing_returns_clean_503(chat):
    make, _ = chat
    stub = LLMStub([OVERLOADED, UNAVAILABLE])
    response = _post(make(stub, LLM_BASE_URL=GEMINI_URL, LLM_MODEL="a", LLM_FALLBACK_MODELS="b"),
                     "my black wallet")
    assert response.status_code == 503
    data = response.json()
    assert "2 models tried" in data["detail"]
    assert data["fallback"]["url"] == "/?q=wallet"
    assert FAKE_KEY not in response.text and "tok-student" not in response.text


def test_bad_mcp_token_returns_401_before_any_llm_call(chat, monkeypatch):
    make, _ = chat

    @asynccontextmanager
    async def rejecting(url, headers, **_kwargs):
        request = httpx.Request("POST", url)
        raise httpx.HTTPStatusError("401", request=request,
                                    response=httpx.Response(401, request=request))
        yield  # pragma: no cover

    monkeypatch.setattr(agent, "streamablehttp_client", rejecting)
    stub = LLMStub([])
    response = _post(make(stub, LLM_BASE_URL=GEMINI_URL, LLM_FALLBACK_MODELS="b"))
    assert response.status_code == 401
    assert stub.requests == []


# ------------------------------------------------------------- guest mode


@pytest.fixture
def guest(chat):
    make, holder = chat
    agent.GUEST_LIMITER.hits.clear()
    SEEN_HEADERS.clear()

    def make_guest(stub, **env):
        tokens = {GUEST_TOKEN: "readonly", "tok-student-a-test": "student_a"}
        base = {"ASSISTANT_PUBLIC_READONLY_ENABLED": "true", "API_TOKENS_JSON": json.dumps(tokens),
                "LLM_BASE_URL": GEMINI_URL}
        base.update(env)
        return make(stub, **base)

    yield make_guest
    agent.GUEST_LIMITER.hits.clear()


def _guest_post(client, message="any umbrellas?", ip=None):
    headers = {"X-Forwarded-For": ip} if ip else {}
    return client.post("/assistant/guest-chat", json={"message": message}, headers=headers)


def test_guest_chat_disabled_by_default(chat):
    make, _ = chat
    stub = LLMStub([])
    client = make(stub)
    assert _guest_post(client).status_code == 404
    assert stub.requests == []
    page = client.get("/assistant").text
    assert 'data-guest-mode="false"' in page


def test_guest_chat_needs_a_readonly_token_on_the_server(guest):
    stub = LLMStub([])
    client = guest(stub, API_TOKENS_JSON=json.dumps({"tok-x": "student_a"}))
    response = _guest_post(client)
    assert response.status_code == 503 and stub.requests == []


def test_guest_chat_uses_server_side_readonly_token_and_read_tools_only(guest):
    stub = LLMStub([_tool_turn(), _final("Report 7 is open.")])
    client = guest(stub)

    response = _guest_post(client)

    assert response.status_code == 200, response.text
    data = response.json()
    assert data["reply"] == "Report 7 is open." and data["mode"] == "guest-readonly"
    assert SEEN_HEADERS == [{"Authorization": f"Bearer {GUEST_TOKEN}"}]
    assert GUEST_TOKEN not in response.text
    first = stub.requests[0][1]
    assert [t["function"]["name"] for t in first["tools"]] == ["search_reports"]
    assert "GUEST MODE" in first["messages"][0]["content"]
    assert first["messages"][0]["role"] == "system"

    page = client.get("/assistant").text
    assert 'data-guest-mode="true"' in page and GUEST_TOKEN not in page


def test_guest_chat_limits_message_length(guest):
    stub = LLMStub([])
    response = _guest_post(guest(stub), "x" * 501)
    assert response.status_code == 422 and stub.requests == []


def test_guest_chat_rate_limited_per_ip_with_retry_after(guest):
    stub = LLMStub([_final()] * 6)
    client = guest(stub)

    for _ in range(4):
        assert _guest_post(client, ip="198.51.100.7").status_code == 200
    limited = _guest_post(client, ip="198.51.100.7")
    assert limited.status_code == 429
    assert 1 <= int(limited.headers["retry-after"]) <= 61
    assert "fallback" in limited.json()
    assert _guest_post(client, ip="198.51.100.8").status_code == 200  # other IP still served
    assert len(stub.requests) == 5  # the limited request never reached the LLM


def test_token_chat_still_requires_bearer_when_guest_enabled(guest):
    stub = LLMStub([])
    client = guest(stub)
    response = client.post("/assistant/chat", json={"message": "hi"})
    assert response.status_code == 401 and stub.requests == []


def test_sliding_window_limiter_rules():
    limiter = agent.SlidingWindowLimiter([("ip", 2, 60.0), ("global", 3, 60.0)])
    assert limiter.check("a", now=0) is None
    assert limiter.check("a", now=1) is None
    assert limiter.check("a", now=2) == pytest.approx(58.0)
    assert limiter.check("b", now=3) is None
    assert limiter.check("c", now=4) == pytest.approx(56.0)  # global cap of 3
    assert limiter.check("a", now=61) is None  # window slid


def test_client_ip_prefers_proxy_added_forwarded_for():
    request = SimpleNamespace(headers={"x-forwarded-for": "1.1.1.1, 203.0.113.9"},
                              client=SimpleNamespace(host="172.18.0.5"))
    assert agent._client_ip(request) == "203.0.113.9"
    request = SimpleNamespace(headers={}, client=SimpleNamespace(host="172.18.0.5"))
    assert agent._client_ip(request) == "172.18.0.5"


# ------------------------------------------------------ report cards / page


def test_report_card_whitelists_public_fields_and_validates_id():
    card = agent._report_card({
        "id": 7, "title": " Blue umbrella ", "report_type": "found", "status": "open",
        "campus_location": "Library", "item_date": "2026-12-19",
        "contact_note": "call 010 1234 5678", "owner_id": "student_a", "description": "x",
    })
    assert card == {"id": 7, "url": "/reports/7", "title": "Blue umbrella", "report_type": "found",
                    "status": "open", "campus_location": "Library", "item_date": "2026-12-19"}
    for bad in ({"id": True, "title": "x"}, {"id": -1, "title": "x"}, {"id": "7", "title": "x"},
                {"id": 3, "title": ""}, "not a dict"):
        assert agent._report_card(bad) is None
    odd = agent._report_card({"id": 2, "title": "t", "report_type": "<b>", "status": "x",
                              "item_date": "javascript:1"})
    assert odd["report_type"] is None and odd["status"] is None and odd["item_date"] is None


def test_chat_response_includes_report_cards_without_contact_data(chat):
    make, _ = chat
    stub = LLMStub([_tool_turn(), _final("**1 match**\n- Blue umbrella")])
    data = _post(make(stub, LLM_BASE_URL=GEMINI_URL)).json()
    assert data["reports"] == [{"id": 7, "url": "/reports/7", "title": "Blue umbrella",
                                "report_type": None, "status": "open", "campus_location": None,
                                "item_date": "2026-12-19"}]
    assert "contact_note" not in json.dumps(data["reports"])


def test_assistant_page_uses_site_layout_and_hides_token_in_guest_mode(guest):
    client = guest(LLMStub([]))
    page = client.get("/assistant").text
    assert "/static/styles.css" in page and 'href="/assistant"' in page  # site layout + nav
    assert '<details class="panel advanced" id="advanced">' in page    # collapsed in guest mode
    assert 'data-guest-mode="true"' in page and GUEST_TOKEN not in page
    assert "innerHTML" not in page and "insertAdjacentHTML" not in page


def test_assistant_page_token_section_open_when_guest_disabled(chat):
    make, _ = chat
    page = make(LLMStub([])).get("/assistant").text
    assert '<details class="panel advanced" id="advanced" open>' in page
    assert 'data-guest-mode="false"' in page
