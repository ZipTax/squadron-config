# Atlassian MCP access

`mcp/atlassian.hcl` connects Squadron to Atlassian's hosted MCP server, which is how any agent here
reads or writes Jira. The server's tools are available to whatever agent is granted them, so the
access below is a property of the box, not of any one mission.

Squadron authenticates with an API key, sent as `Authorization: Bearer ${vars.atlassian_token}`
to `https://mcp.atlassian.com/v2/mcp`. API-key auth works only on the v2 endpoint. The key lives
in Squadron's vault as the secret variable `atlassian_token`, so nothing secret is in the repo.

## The account

The key belongs to the **Squadron** service account in Atlassian Administration (Directory →
Service accounts). Whatever that account can do, any agent holding a write tool can do, so it is
a dedicated account rather than a person's or Devin's. Devin sessions reach Jira through their own
integrations and are permissioned separately.

- App role: Jira **User**.
- Group: `jira-software-users-taxcloud`, which gives it browse and edit on DEV.
- Key: `squadron-atlassian-mcp`, expiring **2027-12-10**. Scopes:
  - `read:jira:agent-interface` for `getJiraIssue`
  - `write:jira:agent-interface` for `editJiraIssue`
  - `read:jira-work`
  - `read:me` and `read:account`, which the server needs to identify the account and its sites

Granting an agent a tool that needs a scope the key lacks fails at call time, not at load. Check
the scope list above before naming a new tool in `agents.hcl`.

Tools on v2 are not bound to a site, so every Jira call passes `cloudId`. Missions take it from
`vars.jira_cloud_id`.

## A missing key stops the config loading

Squadron resolves a named tool, such as `mcp.atlassian.getJiraIssue`, by asking the server for its
tool list. Without a working key the server lists nothing, so neither `squadron verify` nor a save
in Command Center can load the config:

```
Error: agent 'taxcloud_support_engineer' tools: agents.hcl:75,18-31: Unsupported attribute;
This object does not have an attribute named "getJiraIssue".
```

From inside a running mission the same failure is a refused Jira call. A stage should treat that
as something it could not see, not as an empty answer.

The fix is a working key in `atlassian_token`. A config that does not load cannot be saved from
Command Center either, so set the value before saving anything else:

- On the box: `squadron vars set atlassian_token <key>`.
- From Command Center: the pencil on the `atlassian_token` row of the Variables page.

## Replacing the key

Before 2027-12-10, or as soon as the key may have leaked:

1. In Atlassian Administration, open the Squadron service account and create a new API token
   with the scopes above.
2. Put it in `atlassian_token` (either route above). Setting a variable reloads the config.
3. Check that the Tools page shows `atlassian` on `/v2/mcp` with its tools listed.
4. Revoke the old token on the service account.

## The Devin Sessions field

One field is worth documenting here because a mission depends on it and a wrong id fails silently.
`Devin Sessions` is `customfield_11724` on the DEV project, which is `variable
"jira_sessions_field"`'s default. Only override it if the field is ever rebuilt —
`squadron vars set jira_sessions_field customfield_NNNNN` — and note that a wrong id reads exactly
like a ticket with no field on it, silently. To find an id: read any DEV issue with
`fields=["*all"]` and `expand=names`, or look at the field's URL in Settings → Issues → Custom
fields.

It is a **rich text** paragraph field (Jira lists the type as "Text Field (multi-line)"), which
decides how sessions write it: the value is an ADF document, one paragraph per line, and a plain
string is rejected —

```
"customfield_11724": "rate-fix: https://..."
  → Operation value must be an Atlassian Document

"customfield_11724": {"type": "doc", "version": 1, "content": [
    {"type": "paragraph", "content": [{"type": "text", "text": "rate-fix: https://..."}]}]}
  → ok
```

Reads come back as ADF whatever `responseContentFormat` asks for, so the index a stage parses is
the text of those paragraphs, not a newline-separated string.
