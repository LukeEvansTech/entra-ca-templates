# Sign-in risk

Requires MFA, with a fresh sign-in every time, when Microsoft Entra ID Protection rates a sign-in as medium or high risk. Ships disabled.

Before enabling:

- Check that you have Microsoft Entra ID P2 licences.
- Get users registered for MFA first. An unregistered user is blocked when a sign-in is risky.

Microsoft guidance: [Require MFA for elevated sign-in risk](https://learn.microsoft.com/entra/identity/conditional-access/policy-risk-based-sign-in).

Source: [`templates/04-sign-in-risk.json`](https://github.com/LukeEvansTech/entra-ca-templates/blob/main/templates/04-sign-in-risk.json).
