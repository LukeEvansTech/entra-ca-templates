# Unmanaged device sessions

Asks for sign-in every hour and stops the browser staying signed in, on devices that are neither compliant nor Microsoft Entra hybrid joined. Unregistered devices are included. Ships disabled.

Microsoft's own version of this policy joins the two device checks with `-or`, which also catches a compliant device that is not hybrid joined. This template uses `-and`, so a device that passes either check counts as managed.

Microsoft guidance: [Require reauthentication and disable browser persistence](https://learn.microsoft.com/entra/identity/conditional-access/policy-all-users-persistent-browser).

Source: [`templates/06-unmanaged-device-sessions.json`](https://github.com/LukeEvansTech/entra-ca-templates/blob/main/templates/06-unmanaged-device-sessions.json).
