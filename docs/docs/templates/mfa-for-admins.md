# MFA for admins

Requires MFA for members of 14 administrator roles (Global Admin, Privileged Role Admin, Authentication Admin, etc.). Ships disabled - review break-glass account excludes before enabling.

**Upgrading template 02.** Template 02 now includes Authentication Administrator. To update a policy deployed with 13 roles, place a reviewed copy of `02-mfa-for-admins.json` in a folder of its own. By default, the helper processes every JSON file in `templates/`.

Run `deploy/Deploy-CaTemplates.ps1` with `-Path` set to that folder, your break-glass exclusions and `-WhatIf`. Confirm the preview shows an update to the intended policy and review the `includeRoles` warning. Compare the full template with the current policy and check MFA registration and emergency access before repeating the same command without `-WhatIf`. The update replaces targets, preserves exclusions under `users` and `applications` and keeps the policy state. An enabled policy stays enabled.

The policy covers the 14 roles listed in the template, the same roles as template 07. The repository tests require both shipped role lists to match. For a different scope, copy the templates you want to deploy to a separate directory and edit `includeRoles` there. Review template 07 separately because its authentication strength requires compatible registered methods.

Keep the policy display name unchanged so the deploy helper matches the existing policy. Compare the exclusions in each copy with the current policy and check the break-glass accounts separately. Run the helper with `-Path` pointing to your directory, the required break-glass exclusions and `-WhatIf`. Review the proposed actions and any role warnings. To apply the changes, repeat that command without `-WhatIf`. Use the same directory for future deployments to keep your custom scope.

Source: [`templates/02-mfa-for-admins.json`](https://github.com/LukeEvansTech/entra-ca-templates/blob/main/templates/02-mfa-for-admins.json).
