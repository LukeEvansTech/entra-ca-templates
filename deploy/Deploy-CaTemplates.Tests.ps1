#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

# Graph is mocked throughout: run with Invoke-Pester ./deploy, no tenant needed.

[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '', Justification = 'Pester reads the discovery variables in -ForEach')]
param()

BeforeDiscovery {
    $templates = Get-ChildItem -Path "$PSScriptRoot/../templates/*.json" | ForEach-Object {
        @{ File = $_.Name; Policy = Get-Content -LiteralPath $_.FullName -Raw | ConvertFrom-Json -AsHashtable }
    }
}

Describe 'Deploy-CaTemplates' {

    BeforeAll {
        $script:deploy = "$PSScriptRoot/Deploy-CaTemplates.ps1"
        $script:breakGlass = '99999999-9999-9999-9999-999999999999'

        # Shadow the real cmdlets, so a missing mock can never reach Graph
        function Get-MgContext { [CmdletBinding()] param() }
        function Invoke-MgGraphRequest { param($Method, $Uri, $Body, $ContentType) throw "Unmocked Graph call: $Method $Uri $ContentType $Body" }

        function Get-TenantPolicy($Id, $Name, $State = 'enabled') {
            @{
                id = $Id; displayName = $Name; state = $State
                conditions = @{
                    users        = @{
                        includeUsers = @('All'); excludeUsers = @('tenant-user'); excludeGroups = @('tenant-group'); excludeRoles = @('tenant-role')
                        excludeGuestsOrExternalUsers = @{ guestOrExternalUserTypes = 'serviceProvider' }
                    }
                    applications = @{ includeApplications = @('All'); excludeApplications = @('tenant-app') }
                }
            }
        }
    }

    BeforeEach {
        $script:folder = "$TestDrive/$([guid]::NewGuid())"
        New-Item -ItemType Directory $folder | Out-Null
        @{
            displayName = 'P1'; state = 'disabled'
            conditions = @{
                users        = @{ includeUsers = @('All'); excludeUsers = @(); excludeGroups = @() }
                applications = @{ includeApplications = @('All') }
            }
        } | ConvertTo-Json -Depth 5 | Set-Content "$folder/p1.json"

        $script:writes = [System.Collections.Generic.List[object]]::new()
        $script:tenant = @()
        Mock Get-MgContext { @{ TenantId = 't' } }
        Mock Invoke-MgGraphRequest { @{ value = $tenant } } -ParameterFilter { $Method -eq 'GET' }
        Mock Invoke-MgGraphRequest { $writes.Add(@{ Method = $Method; Uri = $Uri; Json = $Body; Body = $Body | ConvertFrom-Json -AsHashtable }) } -ParameterFilter { $Method -ne 'GET' }
    }

    It 'refuses to run without a break-glass exclusion' {
        { & $deploy -Path $folder } | Should -Throw '*break-glass*'
        { & $deploy -Path $folder -BreakGlassUserId ([guid]::Empty) } | Should -Throw '*break-glass*'
        Should -Invoke Invoke-MgGraphRequest -Times 0 -Exactly
    }

    It 'leaves the state of an existing policy alone' {
        $script:tenant = @(Get-TenantPolicy 'id1' 'P1')
        & $deploy -Path $folder -BreakGlassUserId $breakGlass
        $writes.Count | Should -Be 1
        $writes[0].Method | Should -Be 'PATCH'
        $writes[0].Uri | Should -BeLike '*/id1'
        $writes[0].Body.ContainsKey('state') | Should -BeFalse
    }

    It 'keeps every tenant exclusion on update and adds the break-glass account' {
        $script:tenant = @(Get-TenantPolicy 'id1' 'P1')
        & $deploy -Path $folder -BreakGlassUserId $breakGlass
        $users = $writes[0].Body.conditions.users
        $users.excludeUsers | Sort-Object | Should -Be @($breakGlass, 'tenant-user')
        $users.excludeGroups | Should -Be @('tenant-group')
        $users.excludeRoles | Should -Be @('tenant-role')
        $users.excludeGuestsOrExternalUsers.guestOrExternalUserTypes | Should -Be 'serviceProvider'
        $writes[0].Body.conditions.applications.excludeApplications | Should -Be @('tenant-app')
    }

    It 'does not duplicate a break-glass group the tenant already excludes' {
        $script:tenant = @(Get-TenantPolicy 'id1' 'P1')
        $tenant[0].conditions.users.excludeGroups = @($breakGlass)
        & $deploy -Path $folder -BreakGlassGroupId $breakGlass
        $writes[0].Body.conditions.users.excludeGroups | Should -Be @($breakGlass)
    }

    It 'sends exclusions as JSON arrays, even when there is only one or none' {
        & $deploy -Path $folder -BreakGlassUserId $breakGlass
        $writes[0].Json | Should -BeOfType [string]
        $writes[0].Json -replace '\s' | Should -BeLike "*`"excludeUsers`":``[`"$breakGlass`"``]*"
        $writes[0].Json -replace '\s' | Should -BeLike '*"excludeGroups":`[`]*'
    }

    It 'sends kept exclusions as JSON arrays on update' {
        $script:tenant = @(Get-TenantPolicy 'id1' 'P1')
        $tenant[0].conditions.users.excludeGroups = @()
        & $deploy -Path $folder -BreakGlassUserId $breakGlass
        $writes[0].Json | Should -BeOfType [string]
        $writes[0].Json -replace '\s' | Should -BeLike '*"excludeRoles":`["tenant-role"`]*'
        $writes[0].Json -replace '\s' | Should -BeLike '*"excludeGroups":`[`]*'
        $writes[0].Json -replace '\s' | Should -BeLike '*"excludeApplications":`["tenant-app"`]*'
    }

    It 'warns when an update changes who a live policy targets' {
        $script:tenant = @(Get-TenantPolicy 'id1' 'P1')
        & $deploy -Path $folder -BreakGlassUserId $breakGlass -WhatIf -WarningVariable warnings -WarningAction SilentlyContinue
        $warnings | Should -BeNullOrEmpty
        $tenant[0].conditions.users.includeUsers = @()
        $tenant[0].conditions.users.includeGroups = @('pilot')
        & $deploy -Path $folder -BreakGlassUserId $breakGlass -WhatIf -WarningVariable warnings -WarningAction SilentlyContinue
        "$warnings" | Should -BeLike '*P1*includeUsers*'
        "$warnings" | Should -BeLike '*includeGroups*pilot*'
    }

    It 'creates a new policy in the template state' {
        & $deploy -Path $folder -BreakGlassUserId $breakGlass
        $writes[0].Method | Should -Be 'POST'
        $writes[0].Body.state | Should -Be 'disabled'
        $writes[0].Body.conditions.users.excludeUsers | Should -Be @($breakGlass)
    }

    It 'finds an existing policy that is not on the first page' {
        Mock Invoke-MgGraphRequest { @{ value = @(Get-TenantPolicy 'id0' 'Other'); '@odata.nextLink' = 'https://graph.microsoft.com/next' } } -ParameterFilter { $Method -eq 'GET' -and $Uri -notlike '*next' }
        Mock Invoke-MgGraphRequest { @{ value = @(Get-TenantPolicy 'id1' 'P1') } } -ParameterFilter { $Method -eq 'GET' -and $Uri -like '*next' }
        & $deploy -Path $folder -BreakGlassUserId $breakGlass
        $writes.Count | Should -Be 1
        $writes[0].Uri | Should -BeLike '*/id1'
    }

    It 'changes nothing when two tenant policies share a template name' {
        '{"displayName":"A first","state":"disabled","conditions":{"users":{"includeUsers":["All"]},"applications":{"includeApplications":["All"]}}}' |
            Set-Content "$folder/a.json"
        $script:tenant = @((Get-TenantPolicy 'id1' 'P1'), (Get-TenantPolicy 'id2' 'P1'))
        { & $deploy -Path $folder -BreakGlassUserId $breakGlass } | Should -Throw '*named*P1*'
        $writes.Count | Should -Be 0
    }

    It 'changes nothing when two templates share a name and the tenant has <Existing> such policy' -ForEach @(
        @{ Existing = 0 }
        @{ Existing = 1 }
    ) {
        (Get-Content "$folder/p1.json" -Raw).Replace('"P1"', '"p1"') | Set-Content "$folder/copy.json"
        (Get-Content "$folder/p1.json" -Raw).Replace('"P1"', '"A first"') | Set-Content "$folder/a.json"
        if ($Existing) { $script:tenant = @(Get-TenantPolicy 'id1' 'P1') }
        $message = { & $deploy -Path $folder -BreakGlassUserId $breakGlass } | Should -Throw '*same displayName*' -PassThru
        "$message" | Should -BeLike '*copy.json*'
        "$message" | Should -BeLike '*p1.json*'
        "$message" | Should -Not -BeLike '*a.json*'
        $writes.Count | Should -Be 0
    }

    It 'deploys templates with different names' {
        (Get-Content "$folder/p1.json" -Raw).Replace('"P1"', '"P2"') | Set-Content "$folder/p2.json"
        $script:tenant = @(Get-TenantPolicy 'id1' 'P1')
        & $deploy -Path $folder -BreakGlassUserId $breakGlass
        $writes.Method | Should -Be @('PATCH', 'POST')
        $writes.Body.displayName | Should -Be @('P1', 'P2')
    }

    It 'writes nothing with -WhatIf' {
        & $deploy -Path $folder -BreakGlassUserId $breakGlass -WhatIf
        $writes.Count | Should -Be 0
    }

    It 'deploys the shipped templates' {
        & $deploy -BreakGlassGroupId $breakGlass
        $writes.Count | Should -Be @(Get-ChildItem -Path "$PSScriptRoot/../templates/*.json").Count
        foreach ($w in $writes) { $w.Body.conditions.users.excludeGroups | Should -Be @($breakGlass) }
    }
}

Describe 'Template <File>' -ForEach $templates {
    It 'ships disabled with a target and a control' {
        $Policy.displayName | Should -BeLike '`[entra-ca-templates`] *'
        $Policy.state | Should -Be 'disabled'
        $Policy.conditions.applications.includeApplications | Should -Not -BeNullOrEmpty
        $Policy.conditions.clientAppTypes | Should -Not -BeNullOrEmpty
        @($Policy.conditions.users.includeUsers) + @($Policy.conditions.users.includeRoles) | Where-Object { $_ } | Should -Not -BeNullOrEmpty
        $Policy.grantControls ?? $Policy.sessionControls | Should -Not -BeNullOrEmpty
    }
}

Describe 'Administrator role lists' {
    It 'are the same in templates 02 and 07' {
        $folder = "$PSScriptRoot/../templates"
        $mfa = Get-Content -LiteralPath "$folder/02-mfa-for-admins.json" -Raw | ConvertFrom-Json
        $phishingResistant = Get-Content -LiteralPath "$folder/07-phishing-resistant-mfa-for-admins.json" -Raw | ConvertFrom-Json
        $mfa.conditions.users.includeRoles | Should -Not -BeNullOrEmpty
        $mfa.conditions.users.includeRoles | Sort-Object | Should -Be ($phishingResistant.conditions.users.includeRoles | Sort-Object)
    }
}
