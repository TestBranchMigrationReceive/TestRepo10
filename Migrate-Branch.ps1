# --- Start: Indtast PAT ---
$token = Read-Host "Indtast din GitHub PAT" -AsSecureString
$token = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($token))

$sourceOrg = "TestBranchMigration"
$destOrg = "TestBranchMigrationReceive"  # Hardcoded destination org
$repoName = "TestRepo"  # Hardcoded repo name
$headers = @{
    Authorization = "token $token"
    Accept = "application/vnd.github+json"
    "User-Agent" = "PowerShell"
}

do {
    # --- Interaktiv input ---
    $sourceBranch = Read-Host "Skriv navnet på source branch (fx main)"
    $destBranch = Read-Host "Skriv navnet på destination branch (tryk enter for default 'development')"
    if ([string]::IsNullOrEmpty($destBranch)) { $destBranch = "development" }

    # --- Tjek om destination repo findes, ellers opret ---
    $destUrl = "https://api.github.com/repos/$destOrg/$repoName"
    try {
        Invoke-RestMethod -Uri $destUrl -Headers $headers -Method Get | Out-Null
        Write-Host "Destination repo findes allerede"
    } catch {
        Write-Host "Destination repo findes ikke. Opretter..."
        $body = @{ name = $repoName; private = $true } | ConvertTo-Json
        Invoke-RestMethod -Uri "https://api.github.com/orgs/$destOrg/repos" -Headers $headers -Method Post -Body $body
        Write-Host "Destination repo oprettet"
    }

    # --- Klon, push og ryd op ---
    $tempPath = Join-Path $env:TEMP "$repoName-temp"
    if (Test-Path $tempPath) { Remove-Item $tempPath -Recurse -Force }

    try {
        $sourceUrl = "https://$token@github.com/$sourceOrg/$repoName.git"
        Write-Host "Kloner source branch '$sourceBranch'..."
        git clone --branch $sourceBranch --single-branch --mirror $sourceUrl $tempPath

        Set-Location $tempPath

        # Push alt til destination repo
        $destRepoUrl = "https://$token@github.com/$destOrg/$repoName.git"
        git remote add dest $destRepoUrl
        Write-Host "Pusher hele historikken til $destOrg/$repoName på branch $destBranch..."
        git push dest +refs/*:refs/*

        Write-Host "Migration færdig!"
    } finally {
        Set-Location $env:TEMP
        if (Test-Path $tempPath) { Remove-Item $tempPath -Recurse -Force }
    }

    $continue = Read-Host "Vil du migrere en anden branch? (y/n)"
} while ($continue -eq "y")
