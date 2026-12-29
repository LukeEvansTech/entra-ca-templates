#Requires -Version 7.4
#Requires -Modules @{ ModuleName = 'Microsoft.Graph.Authentication'; ModuleVersion = '2.10.0' }

<#
.SYNOPSIS
    Deploy all Conditional Access policy templates in a folder via Microsoft Graph.

.DESCRIPTION
    Reads every *.json file in the supplied folder, treats each as a Conditional Access policy
    payload, and creates or updates the matching policy by displayName.

    An update never changes the policy's state and never removes an exclusion the tenant already
    has. Everything else in the template, including who and what the policy targets, is overwritten.

    Every policy excludes the break-glass accounts or group you supply, so at least one is required.

    Connect to Microsoft Graph first:
        Connect-MgGraph -Scopes 'Policy.Read.All', 'Policy.ReadWrite.ConditionalAccess'

.PARAMETER Path
    Folder containing CA template *.json files. Defaults to ./templates relative to script.

.PARAMETER BreakGlassUserId
    Object IDs of the emergency access accounts to exclude from every policy.

.PARAMETER BreakGlassGroupId
    Object IDs of groups holding the emergency access accounts to exclude from every policy.

.EXAMPLE
    ./deploy/Deploy-CaTemplates.ps1 -BreakGlassGroupId '11111111-1111-1111-1111-111111111111' -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Path = (Join-Path -Path $PSScriptRoot -ChildPath '../templates'),
    [guid[]]$BreakGlassUserId = @(),
    [guid[]]$BreakGlassGroupId = @()
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$breakGlass = @{
    excludeUsers  = @($BreakGlassUserId | Where-Object { $_ -ne [guid]::Empty } | ForEach-Object { "$_" })
    excludeGroups = @($BreakGlassGroupId | Where-Object { $_ -ne [guid]::Empty } | ForEach-Object { "$_" })
}
if ($breakGlass.excludeUsers.Count + $breakGlass.excludeGroups.Count -eq 0) {
    throw 'No break-glass exclusion supplied. Pass -BreakGlassUserId or -BreakGlassGroupId so these policies cannot lock every administrator out.'
}

$context = Get-MgContext -ErrorAction SilentlyContinue
if (-not $context) {
    throw 'Not connected to Microsoft Graph. Run Connect-MgGraph -Scopes Policy.Read.All, Policy.ReadWrite.ConditionalAccess first.'
}

$resolved = Resolve-Path $Path
$templates = @(Get-ChildItem -Path $resolved -Filter '*.json' -File)
if ($templates.Count -eq 0) {
    Write-Warning "No JSON templates found in $resolved"
    return
}

# Policies are matched by displayName, so two templates with one name would compete for it
$loaded = @(foreach ($t in $templates) {
        @{ File = $t.Name; Payload = Get-Content -LiteralPath $t.FullName -Raw | ConvertFrom-Json -AsHashtable }
    })
foreach ($item in $loaded) {
    $same = @($loaded | Where-Object { $_.Payload['displayName'] -eq $item.Payload['displayName'] })
    if ($same.Count -gt 1) {
        throw "$($same.Count) templates have the same displayName '$($item.Payload['displayName'])': $($same.File -join ', '). Give each one its own name or remove the extra files, then run again. Nothing was changed."
    }
}

# Read every page of existing policies up front so we can match by displayName
$existing = @()
$uri = '/v1.0/identity/conditionalAccess/policies'
while ($uri) {
    $page = Invoke-MgGraphRequest -Method GET -Uri $uri
    $existing += $page['value']
    $uri = $page['@odata.nextLink']
}

# Resolve every match before the first write, so an ambiguous name changes nothing
$plan = foreach ($item in $loaded) {
    $payload = $item.Payload
    $found = @($existing | Where-Object { $_['displayName'] -eq $payload['displayName'] })
    if ($found.Count -gt 1) {
        throw "$($found.Count) policies are named '$($payload['displayName'])'. Rename or remove the duplicates, then run again."
    }
    @{ Payload = $payload; Match = $found | Select-Object -First 1 }
}

foreach ($item in $plan) {
    $payload = $item.Payload
    $match = $item.Match
    $name = $payload['displayName']

    foreach ($key in $breakGlass.Keys) {
        $payload['conditions']['users'][$key] = [string[]]@(@($payload['conditions']['users'][$key]) + $breakGlass[$key] | Where-Object { $_ } | Select-Object -Unique)
    }

    if ($match) {
        # Graph keeps the current value of any property left out of a PATCH
        $payload.Remove('state')

        foreach ($section in 'users', 'applications') {
            $current = $match['conditions'][$section]
            foreach ($key in @($current.Keys | Where-Object { $_ -like 'exclude*' -and $_ -notlike '*@odata*' })) {
                if ($null -eq $current[$key]) { continue }
                if ($current[$key] -is [System.Collections.IDictionary]) {
                    $payload['conditions'][$section][$key] = $current[$key]
                } else {
                    $payload['conditions'][$section][$key] = [string[]]@(@($payload['conditions'][$section][$key]) + $current[$key] | Where-Object { $_ } | Select-Object -Unique)
                }
            }

            foreach ($key in @($current.Keys | Where-Object { $_ -like 'include*' -and $_ -notlike '*@odata*' })) {
                $live = @($current[$key] | Where-Object { $_ } | Sort-Object) | ConvertTo-Json -Compress
                $new = @($payload['conditions'][$section][$key] | Where-Object { $_ } | Sort-Object) | ConvertTo-Json -Compress
                if ($live -ne $new) {
                    Write-Warning "'$name' is '$($match['state'])' and its $key differs from the template. Tenant: $live. The update sets: $new."
                }
            }
        }

        $body = $payload | ConvertTo-Json -Depth 20
        if ($PSCmdlet.ShouldProcess($name, 'Update Conditional Access policy')) {
            Invoke-MgGraphRequest -Method PATCH -Uri "/v1.0/identity/conditionalAccess/policies/$($match['id'])" -Body $body -ContentType 'application/json' | Out-Null
            Write-Information "Updated: $name (state left as '$($match['state'])')" -InformationAction Continue
        }
    } else {
        $body = $payload | ConvertTo-Json -Depth 20
        if ($PSCmdlet.ShouldProcess($name, 'Create Conditional Access policy')) {
            Invoke-MgGraphRequest -Method POST -Uri '/v1.0/identity/conditionalAccess/policies' -Body $body -ContentType 'application/json' | Out-Null
            Write-Information "Created: $name" -InformationAction Continue
        }
    }
}
