# Phishing-resistant MFA for admins

Requires the built-in phishing-resistant MFA strength for the 14 administrator roles Microsoft recommends. Ships disabled.

Before enabling:

- Make sure every administrator has registered a passkey, Windows Hello for Business or a certificate. Anyone who has not is locked out.
- Do not use it with external authentication methods, which do not work with authentication strengths.

Microsoft guidance: [Require phishing-resistant MFA for administrators](https://learn.microsoft.com/entra/identity/conditional-access/policy-admin-phish-resistant-mfa).

Source: [`templates/07-phishing-resistant-mfa-for-admins.json`](https://github.com/LukeEvansTech/entra-ca-templates/blob/main/templates/07-phishing-resistant-mfa-for-admins.json).
