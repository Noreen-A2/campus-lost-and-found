# Network Allowed and Blocked Tests



**Project:** Campus Lost and Found  

**Test Owner:** Jana  

**Related Task:** Task 7 - Prepare allowed/blocked network tests



## 1. Test Objective



The objective is to verify that the network allows only the required traffic and blocks unauthorized access to restricted services.



These tests are prepared for execution after the AWS infrastructure is deployed.



## 2. Network Test Cases



| Test ID | Test Description | Source | Destination | Port | Expected Result |

|---|---|---|---|---|---|

| N1 | Access the web application | Internet | EC2 Public IP | 80 | Allowed |

| N2 | SSH access from an approved team IP | Team IP `/32` | EC2 Public IP | 22 | Allowed |

| N3 | SSH access from an unauthorized IP | Unauthorized IP | EC2 Public IP | 22 | Blocked |

| N4 | Access PostgreSQL from the internet | Internet | EC2 Public IP | 5432 | Blocked |

| N5 | Access PostgreSQL from the application container | App container | Database container | 5432 | Allowed |



## 3. Test Execution Methods



- **N1:** Open the application public URL in a web browser and check that it responds.

- **N2:** Attempt SSH access using an approved team IP address.

- **N3:** Attempt SSH access from an IP address that is not included in the Security Group rule.

- **N4:** Attempt to connect to PostgreSQL through the EC2 public IP on port 5432.

- **N5:** Verify that the application container can communicate with the database container through the internal Docker Compose network.



## 4. Expected Results



- HTTP traffic on port 80 should be accessible.

- SSH traffic on port 22 should be accessible only from approved team IP addresses.

- SSH traffic from unauthorized IP addresses should be blocked.

- PostgreSQL port 5432 should not be accessible from the public internet.

- The application should communicate with PostgreSQL internally.



## 5. Evidence to Collect



After deployment, collect the following evidence:



- Screenshot of the Security Group inbound rules.

- Screenshot showing successful access to the application.

- Evidence of SSH access from an approved IP.

- Evidence that SSH access from an unauthorized IP is blocked.

- Evidence that PostgreSQL is not publicly accessible.

- Evidence of successful internal communication between the application and database containers.



## 6. Test Status



**Status:** Prepared - Not Executed



The tests will be executed after the Solution Architect deploys the AWS infrastructure.



**Important:** No AWS resources have been created or tested as part of preparing this document.

