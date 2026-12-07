# 🩻 Project Autopsy

> Agentic DFIR pipeline — Velociraptor endpoint forensics, Wazuh detection, and Claude AI triage.

## 🔍 Description
Automated digital forensics and incident response for the homelab. When Wazuh
detects suspicious activity, Autopsy triggers targeted Velociraptor hunts on the
affected endpoint, collects forensic artifacts, and uses Claude to analyze
findings and produce an investigation report.

## 🏗️ Architecture
```
ubuntu-webserver ──auditd──► Wazuh manager ── rule 101002 / 101004 ──► custom-autopsy (integratord)
                                                                            │ POST alert JSON (Basic Auth)
                                                                            ▼
Velociraptor server ◄── SSH forced-command key ── n8n "Autopsy - Collection Trigger"
        │
        └─► collection on the client (ubuntu-webserver)        Claude analysis: planned
```

## 🧰 Tech Stack
- Velociraptor 0.77.1 (endpoint forensics / hunting)
- Wazuh (detection & alerting)
- n8n (orchestration)
- Claude API (AI triage & reporting)
- Ubuntu Server / VMware homelab

## ✨ Features
- [x] Velociraptor server + enrolled Linux agent
- [x] Wazuh-triggered collections (Tripwire rules 101002 / 101004 → Velociraptor), validated end to end
- [x] Rule-specific artifacts: 101002 → `Linux.Sys.Users`, 101004 → `Linux.Sys.BashHistory` (verified Dec 7, 2026)
- [ ] History-file metadata (size, change time, symlink target) to prove T1070.003 wiping
- [ ] AI-generated forensic reports

## 🗺️ Roadmap
| Version | Milestone | Status |
|---------|-----------|--------|
| v0.1 | Velociraptor server up, GUI reachable, agent enrolled | ✅ Complete |
| v0.2 | Wazuh alert → hunt trigger | 🔄 In progress: trigger live and rule-specific artifacts verified (see [case study](docs/CASE_STUDY_wazuh_trigger.md)); history-file metadata next |

## 📁 Project Structure
```
project-autopsy/
├── README.md
├── LICENSE
├── docs/
│   ├── CASE_STUDY_client_connectivity.md   # Debugging a silent Velociraptor client enrollment failure
│   ├── CASE_STUDY_n8n_ssh_pipeline.md      # n8n → Velociraptor via a least-privilege SSH bridge
│   └── CASE_STUDY_wazuh_trigger.md         # v0.2: Wazuh alert → n8n → Velociraptor, end to end
└── scripts/
    ├── ssh_forced_command.sh               # Forced command for n8n's SSH key: client + artifact allowlist
    ├── trigger_collection.sh               # Schedules the collection via pyvelociraptor; validates its inputs
    ├── velociraptor_api_reference.sh       # Proven pyvelociraptor calls: list clients, collect, read results
    └── wazuh/
        ├── custom-autopsy                  # Wazuh integration script (reads its secret from a file)
        └── integration-block.xml           # ossec.conf <integration> block (rules 101002, 101004)
```

## ⚙️ Setup & Installation
*(v0.1 docs coming)*

## 🔬 Hunt Artifacts & VQL
The API calls that work so far are in [`scripts/velociraptor_api_reference.sh`](scripts/velociraptor_api_reference.sh): list enrolled clients, schedule a `Generic.Client.Info` collection, and read its results. For the validation case, the bridge now also allows two built-in artifacts:

| Artifact | ATT&CK | What it shows |
|---|---|---|
| `Linux.Sys.Users` | T1136.001 | Accounts from `/etc/passwd`: UID/GID 0 or `/root`-homed accounts stand out |
| `Linux.Sys.BashHistory` | T1070.003 | Lines from shell history files (`/{root,home/*}/.*_history`, the artifact's default). The bridge passes no parameters, so `*rc` / `*_profile` files are **not** searched |

The n8n SSH node picks the artifact from the alert's rule ID: **101002 → `Linux.Sys.Users`**, **101004 → `Linux.Sys.BashHistory`**, anything else → `Generic.Client.Info`. Both mappings were verified end to end on Dec 7, 2026, from a real Wazuh alert to a finished Velociraptor collection (see the [case study](docs/CASE_STUDY_wazuh_trigger.md#rule--artifact-2026-12-07)).

**Known limitation:** `Linux.Sys.BashHistory` returns history *lines*, so a wiped (empty) history file, or one symlinked to `/dev/null` as in the butter case, produces **zero rows**. Proving T1070.003 needs the files' size, change time and symlink target; that is the next artifact.

## 🧪 Validation Case Study
Validation target: re-investigate the Tripwire "butter" incident
(T1136.001 account creation + T1070.003 log clearing) using forensic
artifacts instead of live detection.

The original accounts no longer exist: they were created by Atomic Red Team tests and removed by an
ART cleanup run on July 4, 2026 (see the [Tripwire case study](https://github.com/enak223/project-tripwire/blob/main/CASE_STUDY_butter.md)).
The validation will recreate them in a controlled test, with cleanup verified afterwards.

## 🤖 AI Triage Agent
🚧 Planned after v0.2. Claude will receive the collected artifacts and write the investigation report: what happened, the evidence for it, and recommended response.

## 🏠 Homelab Environment
| Host | Role |
|---|---|
| `ubuntuai` (192.168.248.20) | Velociraptor server, Wazuh, n8n (Docker) |
| `ubuntu-webserver` (192.168.248.139) | Enrolled Velociraptor client and investigation target |

VMware VMs on an isolated 192.168.248.0/24 network. The Velociraptor API listens on 127.0.0.1 only; n8n reaches it through the SSH bridge described in the case study.

## 🔐 Security Notes
Lab-only credentials; self-signed certs; isolated network. The Wazuh → n8n webhook uses its own user and password: the password is kept in a root-only file and a `root:wazuh 640` secret file in the manager, never in the script or this repo.

The n8n → Velociraptor SSH key is restricted by a forced command ([`ssh_forced_command.sh`](scripts/ssh_forced_command.sh)):
it can only collect `Generic.Client.Info`, `Linux.Sys.Users` or `Linux.Sys.BashHistory`, from the one
enrolled client. Anything else is rejected and logged to syslog (tag `autopsy-wrapper`), so a stolen key
can't run arbitrary artifacts. [`trigger_collection.sh`](scripts/trigger_collection.sh) also validates the
client ID and artifact name before building its VQL query, which blocks VQL injection through the quotes.

## 👤 Author
Eliezer Fuentes — [GitHub](https://github.com/enak223) · [LinkedIn](https://www.linkedin.com/in/eliezerfuentes)

## 🪦 Quote
> *"Every contact leaves a trace."* — Edmond Locard
