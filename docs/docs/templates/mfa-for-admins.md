# MFA for admins

Requires MFA for members of 14 administrator roles (Global Admin, Privileged Role Admin, Authentication Admin, etc.). Ships disabled - review break-glass account excludes before enabling.

**Upgrading template 02.** Template 02 now includes Authentication Administrator. To update a policy deployed with 13 roles, place a reviewed copy of `02-mfa-for-admins.json` in a folder of its own. By default, the helper processes every JSON file in `templates/`.

Run `deploy/Deploy-CaTemplates.ps1` with `-Path` set to that folder, your break-glass exclusions and `-WhatIf`. Confirm the preview shows an update to the intended policy and review the `includeRoles` warning. Compare the full template with the current policy and check MFA registration and emergency access before repeating the same command without `-WhatIf`. The update replaces targets, preserves exclusions under `users` and `applications` and keeps the policy state. An enabled policy stays enabled.

The policy covers the 14 roles listed in the template, the same roles as template 07. To cover another directory role, add its role template ID to `includeRoles` in the template.

Source: [`templates/02-mfa-for-admins.json`](https://github.com/LukeEvansTech/entra-ca-templates/blob/main/templates/02-mfa-for-admins.json).
