#!/usr/bin/env python3
"""Make an n8n workflow export safe to commit or share.

Usage:
    python3 sanitize_export.py <exported.json> [output.json]

It:
  * drops instance-specific data: workflow/version ids, instanceId, sharing,
    static data, timestamps, and pinned test data (which can contain API replies);
  * keeps only the *name* of each credential (n8n re-links credentials by name);
  * resets the IDs in the "Config" node to placeholders;
  * refuses to write anything if a value still looks like a key or token.

Credential secrets are never in an n8n export to begin with (they stay
encrypted in the n8n database); this removes everything else that is
account-specific.
"""
import json
import re
import sys

PLACEHOLDERS = {
    "googleSheetId": "PASTE_GOOGLE_SHEET_ID",
    "cloudinaryCloudName": "PASTE_CLOUD_NAME",
    "cloudinaryUploadPreset": "PASTE_UNSIGNED_PRESET",
    "igUserId": "PASTE_INSTAGRAM_BUSINESS_ACCOUNT_ID",
}
DROP_WORKFLOW_KEYS = {
    "id", "versionId", "meta", "shared", "staticData", "createdAt", "updatedAt",
    "triggerCount", "isArchived", "activeVersionId", "homeProject", "parentFolder",
    "scopes", "usedCredentials", "activeVersion", "versionCounter",
    "sourceWorkflowId", "versionMetadata",
}
SECRET_PATTERNS = {
    "Groq key": r"gsk_[A-Za-z0-9]{20,}",
    "Hugging Face token": r"hf_[A-Za-z0-9]{20,}",
    "Meta access token": r"EAA[A-Za-z0-9]{30,}",
    "Bearer token": r"Bearer\s+[A-Za-z0-9._\-]{20,}",
    "access_token value": r"access_token=[A-Za-z0-9._\-]{20,}",
    "Cloudinary URL with secret": r"cloudinary://\d+:[^@\s]+@",
    "private key": r"-----BEGIN [A-Z ]*PRIVATE KEY-----",
}


def sanitize(wf: dict) -> dict:
    wf = {k: v for k, v in wf.items() if k not in DROP_WORKFLOW_KEYS}
    wf["active"] = False
    wf["pinData"] = {}
    wf["tags"] = [{"name": t["name"]} if isinstance(t, dict) else t for t in wf.get("tags", [])]
    for node in wf.get("nodes", []):
        creds = node.get("credentials")
        if creds:
            node["credentials"] = {kind: {"name": c.get("name", "")} for kind, c in creds.items()}
        if node.get("name") == "Config":
            for a in node.get("parameters", {}).get("assignments", {}).get("assignments", []):
                if a.get("name") in PLACEHOLDERS:
                    a["value"] = PLACEHOLDERS[a["name"]]
    return wf


def find_secrets(wf: dict) -> list[str]:
    hits = []
    for node in wf.get("nodes", []):
        blob = json.dumps(node.get("parameters", {}))
        for label, pattern in SECRET_PATTERNS.items():
            if re.search(pattern, blob):
                hits.append(f'{node.get("name")}: looks like a {label}')
    return hits


def main() -> int:
    if len(sys.argv) not in (2, 3):
        print(__doc__)
        return 2
    src = sys.argv[1]
    dst = sys.argv[2] if len(sys.argv) == 3 else src
    with open(src, encoding="utf-8") as f:
        data = json.load(f)
    workflows = data if isinstance(data, list) else [data]

    cleaned = [sanitize(wf) for wf in workflows]
    problems = [hit for wf in cleaned for hit in find_secrets(wf)]
    if problems:
        print("Refusing to write: possible secrets left in node parameters:", file=sys.stderr)
        for p in problems:
            print("  - " + p, file=sys.stderr)
        print("Move them into an n8n credential and export again.", file=sys.stderr)
        return 1

    with open(dst, "w", encoding="utf-8") as f:
        json.dump(cleaned if isinstance(data, list) else cleaned[0], f, indent=2, ensure_ascii=False)
        f.write("\n")
    print(f"Sanitized {len(cleaned)} workflow(s) -> {dst}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
