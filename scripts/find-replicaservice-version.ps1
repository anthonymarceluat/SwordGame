# PowerShell script to help find ReplicaService version info
# Run this from your project root: .\scripts\find-replicaservice-version.ps1

Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "  ReplicaService Version Finder" -ForegroundColor Cyan
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host ""

# Check if wally is installed
Write-Host "[1/4] Checking for Wally installation..." -ForegroundColor Yellow
$wallyCheck = Get-Command wally -ErrorAction SilentlyContinue

if ($wallyCheck) {
    Write-Host "✓ Wally is installed at: $($wallyCheck.Source)" -ForegroundColor Green
    
    # Get wally version
    $wallyVersion = wally --version 2>&1
    Write-Host "  Version: $wallyVersion" -ForegroundColor Gray
} else {
    Write-Host "✗ Wally is not installed or not in PATH" -ForegroundColor Red
    Write-Host "  Install via: cargo install wally-cli" -ForegroundColor Yellow
    Write-Host "  Or use Rokit/Aftman package managers" -ForegroundColor Yellow
}

Write-Host ""

# Try to fetch ReplicaService info from GitHub API
Write-Host "[2/4] Fetching ReplicaService info from GitHub..." -ForegroundColor Yellow

try {
    $repoUrl = "https://api.github.com/repos/madstudioroblox/ReplicaService"
    $response = Invoke-RestMethod -Uri $repoUrl -ErrorAction Stop
    
    Write-Host "✓ Repository found!" -ForegroundColor Green
    Write-Host "  Name: $($response.name)" -ForegroundColor Gray
    Write-Host "  Description: $($response.description)" -ForegroundColor Gray
    Write-Host "  Stars: $($response.stargazers_count)" -ForegroundColor Gray
    Write-Host "  Last Updated: $($response.updated_at)" -ForegroundColor Gray
    Write-Host "  URL: $($response.html_url)" -ForegroundColor Gray
    
    # Try to get releases/tags
    Write-Host ""
    Write-Host "[3/4] Checking for releases..." -ForegroundColor Yellow
    $releasesUrl = "https://api.github.com/repos/madstudioroblox/ReplicaService/releases"
    $releases = Invoke-RestMethod -Uri $releasesUrl -ErrorAction Stop
    
    if ($releases.Count -gt 0) {
        Write-Host "✓ Found $($releases.Count) releases" -ForegroundColor Green
        Write-Host ""
        Write-Host "Latest 5 releases:" -ForegroundColor Cyan
        
        $releases | Select-Object -First 5 | ForEach-Object {
            Write-Host "  • $($_.tag_name) - Published: $($_.published_at)" -ForegroundColor White
            if ($_.prerelease) {
                Write-Host "    (Pre-release)" -ForegroundColor Yellow
            }
        }
        
        $latestRelease = $releases[0]
        Write-Host ""
        Write-Host "Recommended version: $($latestRelease.tag_name)" -ForegroundColor Green
        
    } else {
        Write-Host "! No releases found, checking tags..." -ForegroundColor Yellow
        
        $tagsUrl = "https://api.github.com/repos/madstudioroblox/ReplicaService/tags"
        $tags = Invoke-RestMethod -Uri $tagsUrl -ErrorAction Stop
        
        if ($tags.Count -gt 0) {
            Write-Host "✓ Found $($tags.Count) tags" -ForegroundColor Green
            Write-Host ""
            Write-Host "Latest 5 tags:" -ForegroundColor Cyan
            
            $tags | Select-Object -First 5 | ForEach-Object {
                Write-Host "  • $($_.name)" -ForegroundColor White
            }
            
            Write-Host ""
            Write-Host "Try version: $($tags[0].name)" -ForegroundColor Green
        } else {
            Write-Host "! No tags found either" -ForegroundColor Yellow
        }
    }
    
    # Try to get wally.toml from repo
    Write-Host ""
    Write-Host "[4/4] Checking wally.toml in repository..." -ForegroundColor Yellow
    $wallyTomlUrl = "https://raw.githubusercontent.com/madstudioroblox/ReplicaService/master/wally.toml"
    
    try {
        $wallyContent = Invoke-WebRequest -Uri $wallyTomlUrl -ErrorAction Stop
        Write-Host "✓ Found wally.toml in master branch" -ForegroundColor Green
        
        # Parse version from wally.toml
        if ($wallyContent.Content -match 'version\s*=\s*"([^"]+)"') {
            $version = $matches[1]
            Write-Host "  Package version: $version" -ForegroundColor Gray
        }
        
        # Parse package name
        if ($wallyContent.Content -match 'name\s*=\s*"([^"]+)"') {
            $packageName = $matches[1]
            Write-Host "  Package name: $packageName" -ForegroundColor Gray
        }
    }
    catch {
        # Try main branch instead
        $wallyTomlUrl = "https://raw.githubusercontent.com/madstudioroblox/ReplicaService/main/wally.toml"
        
        try {
            $wallyContent = Invoke-WebRequest -Uri $wallyTomlUrl -ErrorAction Stop
            Write-Host "✓ Found wally.toml in main branch" -ForegroundColor Green
            
            if ($wallyContent.Content -match 'version\s*=\s*"([^"]+)"') {
                $version = $matches[1]
                Write-Host "  Package version: $version" -ForegroundColor Gray
            }
            
            if ($wallyContent.Content -match 'name\s*=\s*"([^"]+)"') {
                $packageName = $matches[1]
                Write-Host "  Package name: $packageName" -ForegroundColor Gray
            }
        }
        catch {
            Write-Host "✗ Could not find wally.toml" -ForegroundColor Red
        }
    }
    
} catch {
    Write-Host "✗ Error fetching from GitHub: $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host ""
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "  Installation Instructions" -ForegroundColor Cyan
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "1. Add to your wally.toml under [dependencies]:" -ForegroundColor Yellow
Write-Host '   ReplicaService = "madstudioroblox/replicaservice@VERSION"' -ForegroundColor White
Write-Host ""
Write-Host "2. Run:" -ForegroundColor Yellow
Write-Host "   wally install" -ForegroundColor White
Write-Host ""
Write-Host "3. Check these version numbers if you need to try different ones:" -ForegroundColor Yellow
Write-Host "   • 3.3.1" -ForegroundColor White
Write-Host "   • 3.4.0" -ForegroundColor White
Write-Host "   • 3.5.0" -ForegroundColor White
Write-Host "   • 4.0.0" -ForegroundColor White
Write-Host ""
Write-Host "4. Visit for more info:" -ForegroundColor Yellow
Write-Host "   • https://wally.run/" -ForegroundColor Cyan
Write-Host "   • https://github.com/madstudioroblox/ReplicaService" -ForegroundColor Cyan
Write-Host "   • https://madstudioroblox.github.io/ReplicaService/" -ForegroundColor Cyan
Write-Host ""
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host ""

# Offer to open URLs
Write-Host "Would you like to:" -ForegroundColor Yellow
Write-Host "  [1] Open Wally.run in browser" -ForegroundColor White
Write-Host "  [2] Open GitHub repo in browser" -ForegroundColor White
Write-Host "  [3] Open documentation in browser" -ForegroundColor White
Write-Host "  [4] Open all in browser" -ForegroundColor White
Write-Host "  [0] Exit" -ForegroundColor White
Write-Host ""

$choice = Read-Host "Enter choice"

switch ($choice) {
    "1" {
        Start-Process "https://wally.run/"
        Write-Host "Opened Wally.run" -ForegroundColor Green
    }
    "2" {
        Start-Process "https://github.com/madstudioroblox/ReplicaService"
        Write-Host "Opened GitHub repository" -ForegroundColor Green
    }
    "3" {
        Start-Process "https://madstudioroblox.github.io/ReplicaService/"
        Write-Host "Opened documentation" -ForegroundColor Green
    }
    "4" {
        Start-Process "https://wally.run/"
        Start-Sleep -Milliseconds 500
        Start-Process "https://github.com/madstudioroblox/ReplicaService"
        Start-Sleep -Milliseconds 500
        Start-Process "https://madstudioroblox.github.io/ReplicaService/"
        Write-Host "Opened all URLs" -ForegroundColor Green
    }
    default {
        Write-Host "Exiting..." -ForegroundColor Gray
    }
}

Write-Host ""
Write-Host "Done! Check INSTALL_REPLICASERVICE.md for detailed instructions." -ForegroundColor Cyan

