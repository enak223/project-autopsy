# 🩻 Project Autopsy

> Agentic DFIR pipeline — Velociraptor endpoint forensics, Wazuh detection, and Claude AI triage.

## 🔍 Description
Automated digital forensics and incident response for the homelab. When Wazuh
detects suspicious activity, Autopsy triggers targeted Velociraptor hunts on the
affected endpoint, collects forensic artifacts, and uses Claude to analyze
findings and produce an investigation report.

## 🏗️ Architecture
*(diagram coming in v0.2 — Wazuh alert → n8n → Velociraptor hunt → Claude analysis)*

## 🧰 Tech Stack
- Velociraptor 0.77.1 (endpoint forensics / hunting)
- Wazuh (detection & alerting)
- n8n (orchestration)
- Claude API (AI triage & reporting)
- Ubuntu Server / VMware homelab

## ✨ Features
- [ ] Velociraptor server + enrolled Linux agent
- [ ] Wazuh-triggered automated hunts
- [ ] AI-generated forensic reports

## 🗺️ Roadmap
| Version | Milestone | Status |
|---------|-----------|--------|
| v0.1 | Velociraptor server up, GUI reachable, agent enrolled | ✅ Complete |
| v0.2 | Wazuh alert → hunt trigger | ⏳ Planned |

## 📁 Project Structure
```
project-autopsy/
├── README.md
├── LICENSE
├── docs/
│   ├── CASE_STUDY_client_connectivity.md   # Debugging a silent Velociraptor client enrollment failure
│   └── CASE_STUDY_n8n_ssh_pipeline.md      # n8n → Velociraptor via a least-privilege SSH bridge
└── scripts/
    └── velociraptor_api_reference.sh       # Proven pyvelociraptor calls: list clients, collect, read results
```

## ⚙️ Setup & Installation
*(v0.1 docs coming)*

## 🔬 Hunt Artifacts & VQL
The API calls that work so far are in [`scripts/velociraptor_api_reference.sh`](scripts/velociraptor_api_reference.sh): list enrolled clients, schedule a `Generic.Client.Info` collection, and read its results. Hunt artifacts for the validation case (new local accounts, cleared logs) are planned for **v0.2**, alongside the Wazuh alert → hunt trigger.

## 🧪 Validation Case Study
Validation target: re-investigate the Tripwire "butter" incident
(T1136.001 account creation + T1070.003 log clearing) using forensic
artifacts instead of live detection.

## 🤖 AI Triage Agent
🚧 Planned after v0.2. Claude will receive the collected artifacts and write the investigation report: what happened, the evidence for it, and recommended response.

## 🏠 Homelab Environment
| Host | Role |
|---|---|
| `ubuntuai` (192.168.248.20) | Velociraptor server, Wazuh, n8n (Docker) |
| `ubuntu-webserver` (192.168.248.139) | Enrolled Velociraptor client and investigation target |

VMware VMs on an isolated 192.168.248.0/24 network. The Velociraptor API listens on 127.0.0.1 only; n8n reaches it through the SSH bridge described in the case study.

## 🔐 Security Notes
Lab-only credentials; self-signed certs; isolated network.

## 👤 Author
Eliezer Fuentes — [GitHub](https://github.com/enak223) · [LinkedIn](https://www.linkedin.com/in/eliezerfuentes)

## 🪦 Quote
> *"Every contact leaves a trace."* — Edmond Locard
