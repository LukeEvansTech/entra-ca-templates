#Requires -Modules Pester, Maester

[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '', Justification = 'Pester reads the discovery variables in -ForEach')]
param()

BeforeDiscovery {
    $tag = @('ConditionalAccess', 'Entra')
    $templates = Get-ChildItem -Path "$PSScriptRoot/../templates/*.json" | ForEach-Object {
        $template = Get-Content -LiteralPath $_.FullName -Raw | ConvertFrom-Json -AsHashtable
        @{ Name = $template['displayName']; Template = $template }
    }
}

BeforeAll {
    $script:tenantPolicies = @()
    $uri = '/v1.0/identity/conditionalAccess/policies'
    while ($uri) {
        # Without this header Graph reports riskRemediation as unknownFutureValue
        $page = Invoke-MgGraphRequest -Method GET -Uri $uri -Headers @{ Prefer = 'include-unknown-enum-members' }
        $script:tenantPolicies += $page['value']
        $uri = $page['@odata.nextLink']
    }
}

Describe "entra-ca-templates policy '<Name>'" -Tag $tag -ForEach $templates {

    BeforeAll {
        $script:policy = $tenantPolicies | Where-Object { $_['displayName'] -eq $Name } | Select-Object -First 1
    }

    It 'exists' {
        $policy | Should -Not -BeNullOrEmpty -Because "the deploy helper should have created '$Name'."
    }

    It 'is enabled or in report-only mode' {
        $policy.state | Should -BeIn @('enabled', 'enabledForReportingButNotEnforced') -Because 'a disabled policy provides zero protection.'
    }

    It 'excludes at least one account or group' {
        $users = $policy.conditions.users
        @($users.excludeUsers) + @($users.excludeGroups) | Where-Object { $_ -and $_ -ne 'GuestsOrExternalUsers' } |
            Should -Not -BeNullOrEmpty -Because 'a policy with no exclusion can lock every administrator out.'
    }

    It 'has the conditions and controls from the template' {
        foreach ($key in 'clientAppTypes', 'signInRiskLevels', 'userRiskLevels') {
            @($policy.conditions.$key | Where-Object { $_ } | Sort-Object) -join ',' |
                Should -Be (@($Template.conditions.$key | Where-Object { $_ } | Sort-Object) -join ',') -Because "$key should match the template."
        }
        foreach ($key in 'includeUsers', 'includeRoles', 'includeGroups') {
            @($policy.conditions.users.$key | Where-Object { $_ } | Sort-Object) -join ',' |
                Should -Be (@($Template.conditions.users.$key | Where-Object { $_ } | Sort-Object) -join ',') -Because "$key should match the template."
        }
        @($policy.conditions.applications.includeApplications | Sort-Object) -join ',' |
            Should -Be (@($Template.conditions.applications.includeApplications | Sort-Object) -join ',')
        $policy.conditions.devices.deviceFilter.mode | Should -Be $Template.conditions.devices.deviceFilter.mode
        $policy.conditions.devices.deviceFilter.rule | Should -Be $Template.conditions.devices.deviceFilter.rule
        @($policy.grantControls.builtInControls | Where-Object { $_ } | Sort-Object) -join ',' |
            Should -Be (@($Template.grantControls.builtInControls | Where-Object { $_ } | Sort-Object) -join ',')
        $policy.grantControls.operator | Should -Be $Template.grantControls.operator
        $policy.grantControls.authenticationStrength.id | Should -Be $Template.grantControls.authenticationStrength.id
        foreach ($key in 'isEnabled', 'frequencyInterval', 'type', 'value') {
            $policy.sessionControls.signInFrequency.$key | Should -Be $Template.sessionControls.signInFrequency.$key
        }
        foreach ($key in 'isEnabled', 'mode') {
            $policy.sessionControls.persistentBrowser.$key | Should -Be $Template.sessionControls.persistentBrowser.$key
        }
    }
}
