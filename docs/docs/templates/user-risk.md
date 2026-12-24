# User risk

Requires risk remediation when Microsoft Entra ID Protection rates a user as high risk. Users with a password change it after MFA. Passwordless users have their sessions revoked and sign in again. Ships disabled.

Before enabling:

- Check that you have Microsoft Entra ID P2 licences.
- Turn on password writeback if you sync users from on-premises.
- Do not combine it with another policy that requires a password change for the same users.
- Exclude guests if you need them unaffected. Microsoft does not support risk remediation for guest and external users.

Microsoft guidance: [Require remediation for risky users](https://learn.microsoft.com/entra/identity/conditional-access/policy-risk-based-user).

Source: [`templates/05-user-risk.json`](https://github.com/LukeEvansTech/entra-ca-templates/blob/main/templates/05-user-risk.json).
