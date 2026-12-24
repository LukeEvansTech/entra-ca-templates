# Compliant device

Requires a device marked compliant by Intune before users can reach Office 365 or the Microsoft admin portals. Ships disabled.

Before enabling:

- Create an Intune compliance policy and check that at least one device is compliant. Without one, everyone in scope is blocked.
- Decide how guests get in. Their devices only count if you trust device claims from their home tenant.
- If you use Microsoft Entra Connect, exclude the Directory Synchronization Accounts role.

Microsoft guidance: [Require device compliance](https://learn.microsoft.com/entra/identity/conditional-access/policy-all-users-device-compliance).

Source: [`templates/03-compliant-device.json`](https://github.com/LukeEvansTech/entra-ca-templates/blob/main/templates/03-compliant-device.json).
