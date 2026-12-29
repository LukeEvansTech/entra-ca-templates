# entra-ca-templates

Microsoft Entra Conditional Access policies as code, plus a Microsoft Graph PowerShell helper to deploy them, plus bundled [Maester](https://maester.dev) tests that verify they are present and in the expected state.

The templates target the small set of CA policies most tenants either already have or should have:

- Block legacy authentication.
- Require MFA for 14 administrator roles.
- Require phishing-resistant MFA for admins.
- Require compliant device for high-impact apps.
- Sign-in risk and user-risk responses.
- Session controls for access from unmanaged devices.

Each policy ships in `disabled` state. Review and adjust it in your tenant, then enable it.

## Status

Early — public seed of an ongoing project. Templates are valid Microsoft Graph payloads but should be reviewed before deployment.

## Layout

```text
templates/        Conditional Access policy JSON, one file per policy.
deploy/           PowerShell helper to deploy templates via Microsoft Graph.
tests/            Maester tests verifying each policy is present and configured.
```

## Quick start

```powershell
Connect-MgGraph -Scopes 'Policy.Read.All', 'Policy.ReadWrite.ConditionalAccess'

# Review a single template
Get-Content ./templates/01-block-legacy-auth.json | ConvertFrom-Json

# Preview, then deploy. A break-glass account or group is required.
$breakGlass = '<object ID of your emergency access group>'
./deploy/Deploy-CaTemplates.ps1 -BreakGlassGroupId $breakGlass -WhatIf
./deploy/Deploy-CaTemplates.ps1 -BreakGlassGroupId $breakGlass

# Verify with Maester
Connect-Maester
Invoke-Maester -Path ./tests
```

## Running it again

The helper matches existing policies by `displayName`. When it updates one:

- The policy's state is left alone, so an enabled policy stays enabled.
- Excluded users, groups, roles, guests and applications are kept. The template's exclusions and your break-glass accounts are added to them.
- Everything else in the template is overwritten, including the users, roles and applications it targets. The helper warns when that changes who or what a policy covers, also with `-WhatIf`. To keep a different target, change the template or rename the policy.

If two policies share a template's name, or two templates in the folder share a name, the helper stops before changing anything. Upper and lower case count as the same name.

**Upgrading template 02.** Template 02 now includes Authentication Administrator. To update a policy deployed with 13 roles, place a reviewed copy of `02-mfa-for-admins.json` in a folder of its own. By default, the helper processes every JSON file in `templates/`.

Run `deploy/Deploy-CaTemplates.ps1` with `-Path` set to that folder, your break-glass exclusions and `-WhatIf`. Confirm the preview shows an update to the intended policy and review the `includeRoles` warning. Compare the full template with the current policy and check MFA registration and emergency access before repeating the same command without `-WhatIf`. The update replaces targets, preserves exclusions under `users` and `applications` and keeps the policy state. An enabled policy stays enabled.

## Templates

| File                                                  | Policy                                                           |
| ----------------------------------------------------- | ---------------------------------------------------------------- |
| `templates/01-block-legacy-auth.json`                 | Block legacy authentication for all users.                       |
| `templates/02-mfa-for-admins.json`                    | Require MFA for 14 administrator roles.                          |
| `templates/03-compliant-device.json`                  | Require a compliant device for Office 365 and the admin portals. |
| `templates/04-sign-in-risk.json`                      | Require MFA when sign-in risk is medium or high.                 |
| `templates/05-user-risk.json`                         | Require risk remediation when user risk is high.                 |
| `templates/06-unmanaged-device-sessions.json`         | Hourly sign-in and no persistent browser on unmanaged devices.   |
| `templates/07-phishing-resistant-mfa-for-admins.json` | Require phishing-resistant MFA for administrators.               |

The two risk policies need Microsoft Entra ID P2 licences, and the compliant device policy needs an Intune compliance policy. See the [documentation](https://lukeevanstech.github.io/entra-ca-templates/) for what to check before enabling each one.

## Tests

`Invoke-Pester ./deploy` tests the deploy helper and the templates with Graph mocked, so it needs no tenant. The Test workflow runs it on every pull request. The Maester tests in `tests/` read your live tenant.

## Contributing

PRs welcome. The tests read every file in `templates/`, so a new template is covered automatically. See [CONTRIBUTING](.github/CONTRIBUTING.md).

## Licence

[MIT](LICENSE).
