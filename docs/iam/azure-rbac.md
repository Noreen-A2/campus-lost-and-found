# Azure RBAC for the bonus deployment (and how it compares to AWS IAM)

**Owner:** Nour (Identity & Storage) · **Issue:** #27 · **Scripts:** `scripts/azure/storage/06-assign-rbac.sh`, `scripts/azure/storage/test-rbac-on-vm.sh`

**Status:** design and scripts ready and tested offline; live results pending the Azure Sync (Azure Operator). Fill in section 4 from the real run.

## 1. What is assigned

| Item | Value |
|---|---|
| Security principal | System-assigned **managed identity** of `vm-clf-app` (type `ServicePrincipal`) |
| Role | **Storage Blob Data Contributor** (built-in): read, write and delete blobs; no account keys, no container management |
| Scope | `/subscriptions/<id>/resourceGroups/rg-clf-bonus/providers/Microsoft.Storage/storageAccounts/stclf<suffix>/blobServices/default/containers/lostfound-photos` |
| Not assigned | Anything at subscription, resource-group or storage-account scope; no Owner, Contributor or Storage Account Contributor |

The container is the narrowest scope a Blob data role can have. It matches the AWS design, where `least-privilege-policy.json` limits the app to `arn:aws:s3:::clf-lab-photos-<account-id>/reports/*` and `/backups/*`.

## 2. Why this role and not another

| Candidate | Rejected because |
|---|---|
| Owner / Contributor on the resource group | Control-plane rights over the VM, network and disks: far beyond photo storage |
| Storage Account Contributor | Can list account keys, and with them reach every container: equivalent to full data access |
| Storage Blob Data Owner | Adds POSIX ACL / ownership management, which the app never needs |
| Storage Blob Data Reader | Read-only: the app must upload and replace photos |
| **Storage Blob Data Contributor at container scope** | **Chosen:** exactly read, write and delete of blobs in one container |

## 3. How the app can use it

Hana's `AzureBlobStorage` adapter (#28) is planned to use `AZURE_STORAGE_CONNECTION_STRING`, which contains the **account key**. A key bypasses RBAC and grants full access to every container in the account. It is the Azure equivalent of the static AWS access key the AWS design avoids.

The RBAC assignment above lets the VM work **without any key**: the Azure SDK's `DefaultAzureCredential` picks up the managed identity from the instance metadata service, just as boto3 picks up LabRole from IMDSv2 on EC2. Whether to switch the adapter is Hana's decision (#28). If it stays on the connection string, the report should name this as the one place where the Azure deployment is less least-privilege than AWS.

SAS URLs: a *service SAS* (signed with the account key, what `05-test-blob-sas.sh` and the adapter create) or a *user delegation SAS* (signed with a key obtained through Entra ID, so it is also governed by RBAC and capped at 7 days). Both are scoped to one blob, read-only and short-lived in this project.

## 4. Verification (to fill in from the Azure Sync)

| Check | Command | Expected | Actual result / evidence link |
|---|---|---|---|
| Only one assignment, container scope | `06-assign-rbac.sh` final table | 1 row, scope ends in `/containers/lostfound-photos` | _pending_ |
| Write / read / list in container | `test-rbac-on-vm.sh` (on VM) | 201 / 200 / 200 | _pending_ |
| List containers (account scope) | same | 403 `AuthorizationPermissionMismatch` | _pending_ |
| Create another container | same | 403 `AuthorizationPermissionMismatch` | _pending_ |

## 5. AWS IAM (LabRole) vs Azure RBAC: what we observed while building both

| Aspect | AWS (core) | Azure (bonus) |
|---|---|---|
| Identity for the server | Instance profile `LabInstanceProfile` → role `LabRole`, credentials from IMDSv2 | System-assigned managed identity, token from IMDS (`169.254.169.254/metadata/identity`) |
| Who chooses the permissions | Fixed by AWS Academy: LabRole is broad, and creating roles or policies is denied (`iam:CreateUser` test) | We create the assignment ourselves (subscription Owner in Azure for Students) |
| How permissions are written | JSON policy document: actions × resources × conditions (`least-privilege-policy.json`, documentation only in the lab) | Built-in role (a fixed action set) + a scope in the resource hierarchy; no JSON needed for the common case |
| Narrowest practical scope | Object key prefix inside a bucket (`reports/*`) | Container (no per-prefix scope without conditions/ABAC) |
| Deny statements | Explicit `Deny` in policies (e.g. TLS-only bucket policy) | RBAC is allow-only; HTTPS is enforced by an account setting (`--https-only`), not a role |
| Data-plane vs control-plane | One IAM system; S3 actions are all in the same policy language | Separate: *control plane* (e.g. Contributor can create a container via `container-rm`) and *data plane* (Blob Data roles read blobs). Owner of the subscription cannot read blobs with its own sign-in until it also has a data role (it can still fetch the account keys) |
| Keys that bypass the model | Long-term access keys (avoided entirely) | Storage account keys and connection strings (enabled by default; see section 3) |
| Propagation | IAM is also eventually consistent, but LabRole is fixed so nothing changes during the project | New assignments can take minutes; first test may return 403 |
| Denied-action proof | `aws iam create-user` → `AccessDenied` | Create or list containers from the VM identity → 403 |
