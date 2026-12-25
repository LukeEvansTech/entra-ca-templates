# MFA for admins

Requires MFA for members of 14 administrator roles (Global Admin, Privileged Role Admin, Authentication Admin, etc.). Ships disabled - review break-glass account excludes before enabling.

The policy covers the 14 roles listed in the template, the same roles as template 07. To cover another directory role, add its role template ID to `includeRoles` in the template.

Source: [`templates/02-mfa-for-admins.json`](https://github.com/LukeEvansTech/entra-ca-templates/blob/main/templates/02-mfa-for-admins.json).
