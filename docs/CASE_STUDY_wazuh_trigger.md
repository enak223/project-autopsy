# Case Study: Wazuh Alert → Velociraptor Collection Trigger (v0.2)

**Date:** 2026-12-06/07 (UTC) · **Result:** working end to end, ~3 s from a new account to a scheduled collection

## Goal
When Wazuh sees one of the two techniques from the Tripwire "butter" incident, start a Velociraptor
collection on the affected host automatically:

| Tripwire rule | Technique | Level |
|---|---|---|
| 101002 | T1136.001 — new local user account created | 10 |
| 101004 | T1070.003 — `.bash_history` modified | 9 |

A level threshold was rejected on purpose: level 12+ would also catch SSH brute force (Tripwire
101006/101007) and start a forensic collection on every attack wave.

## Path
```
ubuntu-webserver (auditd) → Wazuh manager: rule 101002 / 101004
  → integratord runs custom-autopsy (rule_id filter in ossec.conf)
  → POST alert JSON → n8n webhook /webhook/wazuh-alert (Basic Auth)
  → "Autopsy - Collection Trigger" workflow → SSH (forced-command key) → Velociraptor server
  → collection scheduled on client C.3c3bbb15ad3ee0d4 (ubuntu-webserver)
```
Files: [`scripts/wazuh/custom-autopsy`](../scripts/wazuh/custom-autopsy) and
[`scripts/wazuh/integration-block.xml`](../scripts/wazuh/integration-block.xml).

## Secret handling
The first version of the script had the webhook password hardcoded, and that password was Wazuh's public
example value. Now:
- a new random 24-character password, stored root-only on the host and copied into the container as
  `/var/ossec/integrations/custom-autopsy.secret` (`root:wazuh`, `640`), which the script reads;
- a dedicated webhook user `autopsy-webhook` (it used to send `wazuh-wui`, the Wazuh API admin name);
- a dedicated n8n credential, **Autopsy – webhook Basic Auth**. The webhook had been sharing the `wazuh`
  credential that the CASEFILE workflow uses to log in to the Wazuh API.

The script therefore contains no secret and is published here.

## What broke on the way (and the fixes)
| # | Symptom | Cause | Fix |
|---|---|---|---|
| 1 | Integration block added, manager restarted, block not live | **wazuh-docker bug ([#2732](https://github.com/wazuh/wazuh-docker/issues/2732))**: `0-wazuh-init` deletes `data_tmp` after its first run; on later starts the empty `var/multigroups` re-seed fails, the script exits before `mount_files`, so host `ossec.conf` edits are silently ignored | Diffed live vs mounted config (only difference: the new block), then `cp /wazuh-config-mount/etc/ossec.conf /var/ossec/etc/ossec.conf` + `wazuh-control restart` inside the container |
| 2 | Alert fired, script never ran | `wazuh-integratord: ERROR: At wpopenv(): file 'integrations/custom-autopsy' has write permissions` — owned `wazuh:wazuh`, writable by the user integratord runs as | `chown root:wazuh` + `chmod 750` |
| 3 | Script ran, n8n answered **403** | n8n 2.23.2 separates **Save** from **Publish**: the saved draft had the new credential, the live webhook still used the old one | Published the workflow |
| 4 | (during the change) | The shared `wazuh` credential was edited by mistake in the n8n UI | Restored and verified: user `wazuh-wui`, password matches the stored one, Wazuh API login HTTP 200 |

Also checked and safe: a wrong password and the old user both get HTTP 403 without starting the workflow.

## End-to-end evidence (2026-12-07, UTC)
| Step | Time |
|---|---|
| `useradd autopsy_e2e_test` on ubuntu-webserver | 01:14:55 |
| Wazuh alert 101002 (agent `ubuntu-webserver`) | 01:14:56.944 |
| `custom-autopsy` FIRED | 01:14:57.292 |
| n8n `200 {"message":"Workflow was started"}` | 01:14:57.307 |
| n8n run 11217 `success`, SSH exit 0 | 01:14:57.302 → 01:14:58.061 |
| Velociraptor: `{"status":"ok","client_id":"C.3c3bbb15ad3ee0d4","artifact":"Generic.Client.Info","flow_id":"F.DCB0H4HR72CA0"}` | — |

The test account was deleted afterwards.

## Rule → artifact (2026-12-07)
The n8n SSH node now sends the artifact that matches the alert (published workflow version `ef44eeda`):
```
{{ ({"ubuntu-webserver":"C.3c3bbb15ad3ee0d4"})[$json.body?.agent?.name] || "UNMAPPED" }} {{ ({"101002":"Linux.Sys.Users","101004":"Linux.Sys.BashHistory"})[$json.body?.rule?.id] || "Generic.Client.Info" }}
```
The forced-command wrapper still checks both words against its allow-list, so n8n cannot ask for anything else.
Note that n8n 2.x needs **Publish** after **Save**: the first attempt was saved but not published, and the live
version still sent `Generic.Client.Info` (caught by comparing the draft and the published version in n8n's database).

| Test (UTC) | Trigger | n8n run | Velociraptor flow | Result |
|---|---|---|---|---|
| 18:34:27 | `useradd autopsy_e2e_test` → 101002 | 11262, success | `F.DCBFODVPHF9OQ` `Linux.Sys.Users` | `autopsy_e2e_test` (UID 1007) listed next to `root` (UID 0) |
| 19:01:11 | `cat /dev/null > ~/.bash_history` → 101004 | 11277, success | `F.DCBG4UKKA504G` `Linux.Sys.BashHistory` | `FINISHED` 19:01:14, **0 rows** |

**Finding:** the 101004 collection worked but found nothing, because `Linux.Sys.BashHistory` returns history
*lines* and the wiped file has none. The butter technique (`.bash_history` → `/dev/null`) would also return
zero rows. To show that history was wiped, Autopsy needs the history files' **size, change time and symlink
target**. The wrapper passes no parameters, so the plan is a small custom artifact with its glob built in,
added to the allow-list.

Cleanup: the test account was deleted, and the wiped history was restored from a backup with a Python file
copy (not one of the programs 101004 watches, so no second collection).

## Open items
- History-file metadata artifact for T1070.003 (see above).
- The secret is read before the script's `try:` block, so a missing or unreadable secret file would crash
  the script without a log line. Low risk (the file is checked above) but worth moving inside `try:`.
- Until #2732 is fixed upstream, any future `ossec.conf` change needs the same manual copy.
