param([switch]$CheckOnly, [switch]$Force)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
# Nonzero native exit codes are interpreted explicitly below (including ancestry false).
if (Get-Variable PSNativeCommandUseErrorActionPreference -ErrorAction SilentlyContinue) {
  $PSNativeCommandUseErrorActionPreference = $false
}
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
function Report([string]$Status) { Write-Output "VMC_BOOTSTRAP status=$Status" }
function GitValue([string[]]$Arguments) {
  $value = & git @Arguments 2>$null
  if ($LASTEXITCODE -ne 0) { throw "Git inspection failed: $($Arguments[0])" }
  return (($value | Out-String).Trim())
}
Push-Location $repo
$lock = $null
$ownsLock = $false
$oldPrompt = $env:GIT_TERMINAL_PROMPT
try {
  if ((GitValue @('rev-parse','--show-toplevel')).Replace('/','\') -ine $repo.Replace('/','\')) { Report invalid-checkout; return }
  try { $branch = GitValue @('symbolic-ref','--quiet','--short','HEAD') } catch { Report detached; return }
  if ($branch -cnotin @('main','feat/engineering-skills-v1')) { Report unsupported-channel; return }
  try { $upstream = GitValue @('rev-parse','--symbolic-full-name','@{upstream}') } catch { Report no-upstream; return }
  if ($upstream -cne "refs/remotes/origin/$branch") { Report unexpected-upstream; return }
  try { $remote = GitValue @('remote','get-url','origin') } catch { Report unexpected-remote; return }
  if ($remote -cnotin @(
    'https://github.com/vtmattedi/VMCSkills','https://github.com/vtmattedi/VMCSkills.git',
    'git@github.com:vtmattedi/VMCSkills','git@github.com:vtmattedi/VMCSkills.git',
    'ssh://git@github.com/vtmattedi/VMCSkills','ssh://git@github.com/vtmattedi/VMCSkills.git'
  )) { Report unexpected-remote; return }
  if (GitValue @('status','--porcelain','--untracked-files=normal')) { Report dirty; return }
  $head = GitValue @('rev-parse','HEAD')
  $state = Join-Path (GitValue @('rev-parse','--absolute-git-dir')) 'vmcskills-bootstrap'
  New-Item -ItemType Directory -Force -Path $state | Out-Null
  $lock = Join-Path $state 'lock'
  try { New-Item -ItemType Directory -Path $lock -ErrorAction Stop | Out-Null; $ownsLock = $true } catch { Report busy; return }
  $mode = if ($CheckOnly) { 'check' } else { 'auto' }
  $cache = Join-Path $state "$mode.cache"
  $pending = Join-Path $state 'install-pending'
  function SaveStatus([string]$Status, [string]$Revision) {
    $stamp = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    Set-Content -LiteralPath "$cache.tmp" -Value "$stamp|$branch|$remote|$Revision|$Status" -Encoding ASCII
    Move-Item -LiteralPath "$cache.tmp" -Destination $cache -Force
    Report $Status
  }
  if ((GitValue @('symbolic-ref','--quiet','--short','HEAD')) -cne $branch -or (GitValue @('rev-parse','HEAD')) -cne $head) { Report checkout-changed; return }
  if (GitValue @('status','--porcelain','--untracked-files=normal')) { Report dirty; return }
  if (-not $CheckOnly -and (Test-Path -LiteralPath $pending)) {
    try { & (Join-Path $repo 'scripts/install.ps1') | Out-Host } catch { Report install-failed; return }
    Remove-Item -LiteralPath $pending -Force
    Remove-Item -LiteralPath $cache -Force -ErrorAction SilentlyContinue
  }
  if (-not $Force -and (Test-Path -LiteralPath $cache)) {
    $parts = (Get-Content -LiteralPath $cache -Raw).Trim().Split('|')
    $stamp = [long]0
    if ($parts.Count -eq 5 -and [long]::TryParse($parts[0], [ref]$stamp) -and $stamp -ge 0) {
      $age = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() - $stamp
      if ($age -ge 0 -and $age -lt 900 -and $parts[1] -ceq $branch -and $parts[2] -ceq $remote -and $parts[3] -ceq $head) {
        Report "cached-$($parts[4])"; return
      }
    }
  }
  $env:GIT_TERMINAL_PROMPT = '0'
  $ref = "refs/vmcskills/bootstrap/$branch"
  & git fetch --no-tags --no-recurse-submodules origin "+refs/heads/${branch}:$ref" | Out-Host
  if ($LASTEXITCODE -ne 0) { SaveStatus offline $head; return }
  $tip = GitValue @('rev-parse','--verify',"$ref^{commit}")
  if ($head -ceq $tip) { SaveStatus current $head; return }
  & git merge-base --is-ancestor $tip $head
  if ($LASTEXITCODE -eq 0) { SaveStatus ahead $head; return }
  if ($LASTEXITCODE -ne 1) { Report ancestry-failed; return }
  & git merge-base --is-ancestor $head $tip
  if ($LASTEXITCODE -eq 1) { SaveStatus diverged $head; return }
  if ($LASTEXITCODE -ne 0) { Report ancestry-failed; return }
  if ($CheckOnly) { SaveStatus available $head; return }
  if ((GitValue @('symbolic-ref','--quiet','--short','HEAD')) -cne $branch -or (GitValue @('rev-parse','HEAD')) -cne $head -or (GitValue @('remote','get-url','origin')) -cne $remote -or (GitValue @('rev-parse','--symbolic-full-name','@{upstream}')) -cne $upstream) { Report checkout-changed; return }
  if (GitValue @('status','--porcelain','--untracked-files=normal')) { Report dirty; return }
  New-Item -ItemType File -Path $pending -Force | Out-Null
  & git merge --ff-only --no-autostash $tip | Out-Host
  if ($LASTEXITCODE -ne 0) { Report update-failed; return }
  try { & (Join-Path $repo 'scripts/install.ps1') | Out-Host } catch { Report install-failed; return }
  Remove-Item -LiteralPath $pending -Force
  SaveStatus current (GitValue @('rev-parse','HEAD')) | Out-Null
  Report updated
} catch {
  Write-Warning $_.Exception.Message
  Report inspection-failed
} finally {
  $env:GIT_TERMINAL_PROMPT = $oldPrompt
  if ($ownsLock) { Remove-Item -LiteralPath $lock -ErrorAction SilentlyContinue }
  Pop-Location
}
