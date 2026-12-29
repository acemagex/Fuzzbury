<#
.SYNOPSIS
  Checks an OKF bundle for problems.

.DESCRIPTION
  - Every concept (.md other than index.md and log.md) has frontmatter with a
    non-empty `type` (OKF 0.2 conformance), written in the supported YAML
    profile (see PROFILE.md in the okf-knowledge plugin).
  - A Knowledge v2 page (`kind:` instead of `type:`) has title, summary, status
    (active or draft) and updated; so has a v2 index.md (a router). Its index lists it in any form (a table row,
    a bullet) and says when to read it, so the index-line rules below are for
    `type:` concepts in an index that is not itself a v2 router.
  - AGENTS.md and CLAUDE.md are agent guides, not concepts: only their links are
    checked. Files under an archive/ folder are history, and not checked at all.
  - Every concept is listed in its folder's index.md, every folder in its
    parent's index.md (as `name/` or `name/index.md`).
  - Markdown links and `files` entries point at things that exist.
  - An index line that gives a description repeats the concept's. Where an
    index has a "# Disabled" heading, deprecated concepts sit under it and
    nothing else does.
  - Every footnote has a `sources` entry or a definition in the body.
  - A `sources` path that's gone is a warning: the claim was read from a file
    no longer there. Skipped in CI, where git-ignored files such as jars never
    exist, and on deprecated concepts.
  - Pinned versions (the -PinsKey mapping) match the manifest (-Manifest).
    Without -Bundle, -Manifest or -PinsKey, each comes from
    .claude/knowledge.json (`bundle`, `manifest` or its older name `modlist`,
    `pinsKey`) by okf-knowledge's rules, else knowledge, reference\modlist.csv
    and `mods`. A knowledge.json that holds no JSON object stops the checker.
  - A Backlog concept's item lines are ASCII, well formed (open, claimed with
    owner and time, or done with a date) and have unique IDs.
  - Reserve and ReserveArchive concepts' item lines likewise: a size tag and
    an added date, open or claimed in the reserve, done or archived (with a
    reason) in the archive.
  Exits with code 1 if anything is wrong.

  Size limits by concept type are warnings, printed as "warning:" lines; with
  warnings only, it exits 0. Status: at most 8 "In progress" items and 60
  lines. Lessons: at most 60, of 400 characters each. Reserve: at most 20 items.

  The same lint rules live in okf-knowledge/hooks/okf.ts; both are tested
  against okf-knowledge/fixtures.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\check-knowledge.ps1
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\check-knowledge.ps1 -Bundle fixtures\bundle -Manifest fixtures\manifest.csv
#>
param(
    [string]$Bundle,
    [string]$Manifest,
    [string]$PinsKey
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
# The defaults come from .claude/knowledge.json, read by okf-knowledge's rules
# (okf.ts loadConfig): `bundle`, `manifest` (or its older name `modlist`) and
# `pinsKey` (a plain identifier); a relative path is from the project, an
# absolute one stays. Then the old fixed defaults. A knowledge.json that exists
# but holds no JSON object stops the checker rather than passing silently.
$knowledgeCfg = $null
$knowledgeCfgPath = Join-Path $root '.claude\knowledge.json'
if (Test-Path -LiteralPath $knowledgeCfgPath) {
    try { $knowledgeCfg = [IO.File]::ReadAllText($knowledgeCfgPath) | ConvertFrom-Json }
    catch { throw ".claude/knowledge.json can't be read as JSON: $($_.Exception.Message)" }
    if ($knowledgeCfg -isnot [System.Management.Automation.PSCustomObject]) { throw ".claude/knowledge.json can't be read as JSON: it holds no object" }
}
# Names match case-sensitively, as in JavaScript: okf ignores a `Manifest` key.
function Get-CfgText([string]$name) {
    if (-not $knowledgeCfg) { return $null }
    $prop = @($knowledgeCfg.PSObject.Properties | Where-Object { $_.Name -ceq $name }) | Select-Object -First 1
    if ($prop -and $prop.Value -is [string] -and $prop.Value.Trim()) { return $prop.Value }
    return $null
}
function Resolve-FromRoot([string]$p) {
    if ([IO.Path]::IsPathRooted($p)) { return $p }
    return Join-Path $root $p
}
if (-not $Bundle) {
    $b = Get-CfgText 'bundle'
    $Bundle = Resolve-FromRoot $(if ($b) { $b.TrimEnd('\', '/') } else { 'knowledge' })
}
if (-not $Manifest) {
    $m = Get-CfgText 'manifest'
    if (-not $m) { $m = Get-CfgText 'modlist' }
    $Manifest = Resolve-FromRoot $(if ($m) { $m } else { 'reference\modlist.csv' })
}
if (-not $PinsKey) {
    $k = Get-CfgText 'pinsKey'
    # ASCII and \z: .NET's \w takes any letter and its $ allows a final newline.
    $PinsKey = if ($k -and $k -cmatch '^[A-Za-z_][A-Za-z0-9_]*\z') { $k } else { 'mods' }
}
$bundle = (Resolve-Path $Bundle).Path
$problems = New-Object System.Collections.Generic.List[string]
$warnings = New-Object System.Collections.Generic.List[string]

# id -> pinned version. Disabled rows first, so enabled ones win when two share an ID.
$versions = @{}
if (Test-Path -LiteralPath $Manifest -PathType Leaf) {
    foreach ($row in Import-Csv -LiteralPath $Manifest | Sort-Object { $_.enabled -eq 'True' }) {
        foreach ($id in ($row.mod_ids -split ' ' | Where-Object { $_ })) { $versions[$id] = $row.version }
    }
}

# The supported YAML profile: top-level `key: value` lines; indented lines only
# under a key with an empty value (block lists/maps such as sources, verified);
# no block scalars, no tabs.
function Get-LintProblems([string]$front) {
    $out = @()
    $lines = $front -split '\r?\n'
    $openBlock = $false
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        $n = $i + 2  # line 1 is the opening ---
        if ($line -match '^\s*$' -or $line -match '^\s*#') { continue }
        if ($line -match '\t') { $out += "unsupported YAML on line ${n}: tab"; continue }
        if ($line -match '^[A-Za-z_][A-Za-z0-9_]*:(.*)$') {
            $value = $Matches[1].Trim()
            # Report a block scalar once and skip its indented content.
            if ($value -match '^[|>][+-]?\d*$') { $out += "unsupported YAML on line ${n}: block scalar"; $openBlock = $true; continue }
            $openBlock = ($value -eq '')
            continue
        }
        if ($line -match '^\s+' -and $openBlock) { continue }
        $out += "unsupported YAML on line ${n}"
    }
    return $out
}

# Size limits by type (okf.ts conceptWarnings counts the same way): lines
# exclude one trailing empty line; the "In progress" section runs from a
# heading of that name (any level, any case) to the next heading of the same
# or a higher level; an item is a non-indented -, *, + or 1. line. A lesson is
# such a line in the body: counting lines instead rewarded folding new lessons
# into old ones.
function Get-SizeWarnings([string]$text, [string]$front, [string]$body) {
    $out = @()
    $type = ''
    $t = [regex]::Match($front, '(?m)^type:[ \t]*(.+?)[ \t]*\r?$')
    if ($t.Success) { $type = $t.Groups[1].Value.Trim('"', "'") }
    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.AddRange([string[]]($text -split '\r?\n'))
    if ($lines.Count -gt 0 -and $lines[$lines.Count - 1] -eq '') { $lines.RemoveAt($lines.Count - 1) }
    if ($type -ceq 'Status') {
        $level = 0
        $items = 0
        foreach ($line in $lines) {
            $h = [regex]::Match($line, '^(#{1,6})\s+(.*?)\s*$')
            if ($h.Success) {
                if ($level -and $h.Groups[1].Value.Length -le $level) { $level = 0 }
                if (-not $level -and $h.Groups[2].Value -match '^(?i)in progress$') { $level = $h.Groups[1].Value.Length }
                continue
            }
            if ($level -and $line -match '^([-*+]|\d+\.)\s') { $items++ }
        }
        if ($items -gt 8) { $out += "In progress has $items items (at most 8)" }
        if ($lines.Count -gt 60) { $out += "$($lines.Count) lines (at most 60)" }
    } elseif ($type -ceq 'Lessons') {
        $lessons = @($body -split '\r?\n' | Where-Object { $_ -match '^([-*+]|\d+\.)\s' })
        if ($lessons.Count -gt 60) { $out += "$($lessons.Count) lessons (at most 60)" }
        $long = @($lessons | Where-Object { $_.Length -gt 400 }).Count
        if ($long) { $out += "lessons over 400 characters: $long" }
    } elseif ($type -ceq 'Reserve') {
        $items = (Get-ReserveItems $text $false).Items
        if ($items -gt 20) { $out += "$items items (at most 20; move the least useful to the archive)" }
    }
    return $out
}

# Reserve and ReserveArchive concepts (okf.ts parseReserve reads them the same
# way): item lines are found as in the backlog, ASCII, and one of
#   - [ ] R-004 [M] title - added 2026-10-18
#   - [~] R-004 [M] title - added 2026-10-18 - owner: <8 hex chars> since 2026-10-20T19:00Z
# in the reserve, or in the archive
#   - [x] R-004 [M] title - added 2026-10-18 - done 2026-10-21
#   - [-] R-009 [L] title - added 2026-10-18 - archived 2026-10-19: <reason>
# Returns the problems and the number of well-formed items. Case-sensitive
# throughout: [regex]::IsMatch, never -match (which ignores case). A .NET `.`
# refuses only `\n`; okf.ts writes it `[^\n]` to match.
function Get-ReserveItems([string]$text, [bool]$archive) {
    $out = @()
    $count = 0
    $first = @{}
    $where = if ($archive) { 'archive' } else { 'reserve' }
    $date = '\d{4}-\d{2}-\d{2}'
    $lines = $text -split '\r?\n'
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        $n = $i + 1
        if (-not [regex]::IsMatch($line, '^[-*+][ \t]+\[.\](?!\()')) { continue }
        if ([regex]::IsMatch($line, '[^\x00-\x7f]')) { $out += "$where line ${n}: not ASCII"; continue }
        $m = [regex]::Match($line, '^[-*+] \[([ ~x-])\] (R-\d{3,}) \[([SML])\] (.+)$')
        if (-not $m.Success) { $out += "$where line ${n}: malformed item"; continue }
        $box = $m.Groups[1].Value
        $id = $m.Groups[2].Value
        $rest = $m.Groups[4].Value
        $finished = ($box -ceq 'x' -or $box -ceq '-')
        if ($finished -ne $archive) {
            if ($archive) { $out += "$where line ${n}: open and claimed items belong in the reserve" }
            else { $out += "$where line ${n}: done and archived items belong in the archive" }
            continue
        }
        if ($box -ceq ' ' -and -not [regex]::IsMatch($rest, "^(.+?) - added ($date)$")) {
            $out += "$where line ${n}: open item needs a title and `"added <YYYY-MM-DD>`""; continue
        }
        if ($box -ceq '~' -and -not [regex]::IsMatch($rest, "^(.+?) - added ($date) - owner: ([0-9a-f]{8}) since (${date}T\d{2}:\d{2}(?::\d{2})?Z)$")) {
            $out += "$where line ${n}: claim needs `"added <YYYY-MM-DD> - owner: <8-char session id> since <ISO time>`""; continue
        }
        if ($box -ceq 'x' -and -not [regex]::IsMatch($rest, "^(.+?) - added ($date) - done ($date)$")) {
            $out += "$where line ${n}: done needs `"added <YYYY-MM-DD> - done <YYYY-MM-DD>`""; continue
        }
        if ($box -ceq '-' -and -not [regex]::IsMatch($rest, "^(.+?) - added ($date) - archived (${date}): (\S.*)$")) {
            $out += "$where line ${n}: archived needs `"added <YYYY-MM-DD> - archived <YYYY-MM-DD>: <reason>`""; continue
        }
        if ($first.ContainsKey($id)) { $out += "$where line ${n}: duplicate $id (first on line $($first[$id]))"; continue }
        $first[$id] = $n
        $count++
    }
    return @{ Problems = $out; Items = $count }
}

# Backlog concepts (okf.ts parseBacklog reads them the same way): an item line
# is a non-indented -, * or + bullet starting with a one-character box (not a
# link). It must be ASCII and one of:
#   - [ ] B-007 title
#   - [~] B-007 title - owner: <8 hex chars> since 2026-10-14T23:00Z
#   - [x] B-007 title - done 2026-10-15
# Line numbers count from the file's first line. Case-sensitive throughout:
# [regex]::IsMatch, never -match (which ignores case).
function Get-BacklogProblems([string]$text) {
    $out = @()
    $first = @{}
    $lines = $text -split '\r?\n'
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        $n = $i + 1
        if (-not [regex]::IsMatch($line, '^[-*+][ \t]+\[.\](?!\()')) { continue }
        if ([regex]::IsMatch($line, '[^\x00-\x7f]')) { $out += "backlog line ${n}: not ASCII"; continue }
        $m = [regex]::Match($line, '^[-*+] \[([ ~x])\] (B-\d{3,}) (.+)$')
        if (-not $m.Success) { $out += "backlog line ${n}: malformed item"; continue }
        $box = $m.Groups[1].Value
        $id = $m.Groups[2].Value
        $rest = $m.Groups[3].Value
        if ($box -ceq '~' -and -not [regex]::IsMatch($rest, '^(.+?) - owner: ([0-9a-f]{8}) since (\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(?::\d{2})?Z)$')) {
            $out += "backlog line ${n}: claim needs `"owner: <8-char session id> since <ISO time>`""; continue
        }
        if ($box -ceq 'x' -and -not [regex]::IsMatch($rest, '^(.+?) - done (\d{4}-\d{2}-\d{2})$')) {
            $out += "backlog line ${n}: done needs `"done <YYYY-MM-DD>`""; continue
        }
        if ($first.ContainsKey($id)) { $out += "backlog line ${n}: duplicate $id (first on line $($first[$id]))"; continue }
        $first[$id] = $n
    }
    return $out
}

# Knowledge v2 pages (okf.ts lintV2): `kind:` and no `type:`. Case-sensitive.
function Test-V2([string]$front) {
    [regex]::IsMatch($front, '(?m)^kind:[ \t]*\S') -and -not [regex]::IsMatch($front, '(?m)^type:[ \t]*\S')
}
function Get-V2Problems([string]$front) {
    foreach ($key in 'title', 'summary', 'status', 'updated') {
        if (-not [regex]::IsMatch($front, "(?m)^${key}:[ \t]*\S")) { "missing $key" }
    }
    if ([regex]::IsMatch($front, '(?m)^status:[ \t]*\S') -and -not [regex]::IsMatch($front, '(?m)^status:[ \t]*(["'']?)(?:active|draft)\1[ \t]*\r?$')) {
        'status is not active or draft (superseded pages move to archive/)'
    }
}

function Test-Target([string]$fromDir, [string]$target) {
    $path = ($target -split '#')[0]
    if (-not $path) { return $true }
    if ($path.StartsWith('/')) { $full = Join-Path $bundle $path.TrimStart('/') }
    else { $full = Join-Path $fromDir $path }
    Test-Path -LiteralPath $full
}

function Test-Listed([string]$indexPath, [string]$entry) {
    (Test-Path $indexPath) -and ((Get-Content $indexPath -Raw -Encoding UTF8).Contains("]($entry)"))
}

# A folder's index.md as data, read once: each entry's description and the
# top-level heading it sits under, and whether there's a "# Disabled" heading.
$indexCache = @{}
function Get-Index([string]$indexPath) {
    if ($indexCache.ContainsKey($indexPath)) { return $indexCache[$indexPath] }
    $entries = @{}
    $heading = ''
    $hasDisabled = $false
    $isRouter = $false
    if (Test-Path -LiteralPath $indexPath) {
        $ifm = [regex]::Match([IO.File]::ReadAllText($indexPath), '^---\r?\n([\s\S]*?)\r?\n---')
        $isRouter = $ifm.Success -and (Test-V2 $ifm.Groups[1].Value)
        foreach ($line in [IO.File]::ReadAllLines($indexPath)) {
            $h = [regex]::Match($line, '^#\s+(.*?)\s*$')
            if ($h.Success) {
                $heading = $h.Groups[1].Value
                if ($heading -ceq 'Disabled') { $hasDisabled = $true }
                continue
            }
            $m = [regex]::Match($line, '^\* \[[^\]]*\]\(([^)#]+)\)(?: - (.*?))?\s*$')
            if ($m.Success) { $entries[$m.Groups[1].Value] = @{ Description = $m.Groups[2].Value; Heading = $heading } }
        }
    }
    $indexCache[$indexPath] = @{ Entries = $entries; HasDisabled = $hasDisabled; IsRouter = $isRouter }
    return $indexCache[$indexPath]
}

function Get-FrontValue([string]$front, [string]$key) {
    $value = [regex]::Match($front, "(?m)^${key}:[ \t]*(.*?)[ \t]*\r?$").Groups[1].Value
    # Only a matching outer pair is quoting: `Adds the "stock"` keeps its quote.
    $quoted = [regex]::Match($value, '^(["''])(.*)\1$')
    if ($quoted.Success) { $quoted.Groups[2].Value } else { $value }
}

# Footnotes used in the body that neither `sources` nor the body defines. Code
# is left out: `[^id]` in a code span is an example, not a footnote.
function Get-FootnoteProblems([string]$front, [string]$body) {
    $ids = @{}
    foreach ($m in [regex]::Matches($front, '(?m)^\s*-\s*id:[ \t]*(\S+)')) { $ids[$m.Groups[1].Value.Trim('"', "'")] = $true }
    $prose = [regex]::Replace($body, '(?s)```.*?```|`[^`\n]*`', '')
    foreach ($m in [regex]::Matches($prose, '(?m)^\[\^([^\]\s]+)\]:')) { $ids[$m.Groups[1].Value] = $true }
    $seen = @{}
    # Word-like ids only: `[^\n]` in prose is a regex, not a footnote.
    foreach ($m in [regex]::Matches($prose, '\[\^([\w.-]+)\]')) {
        $id = $m.Groups[1].Value
        if ($ids.ContainsKey($id) -or $seen.ContainsKey($id)) { continue }
        $seen[$id] = $true
        "footnote [^$id] has no sources entry or definition"
    }
}

# Local `sources` paths that are gone. A URL, or prose such as a note about a
# transcript, isn't a path. `jar!/entry` and `file#part` name the file first.
function Get-SourceWarnings([string]$front, [string]$dir) {
    foreach ($m in [regex]::Matches($front, '(?m)^\s*resource:[ \t]*(.+?)[ \t]*\r?$')) {
        $value = $m.Groups[1].Value.Trim('"', "'")
        if ($value -match '^[a-zA-Z][a-zA-Z0-9+.-]*:') { continue }
        if ($value -match '\s' -and $value -notmatch '^[./]') { continue }
        $path = ($value -split '[#!]')[0].Trim()
        if ($path -and -not (Test-Target $dir $path)) { "sources path not found: $value" }
    }
}

foreach ($file in Get-ChildItem $bundle -Recurse -Filter *.md) {
    $rel  = $file.FullName.Substring($bundle.Length + 1).Replace('\', '/')
    if ("/$rel" -cmatch '/archive/') { continue }
    # Read raw and drop a BOM explicitly; empty frontmatter (---, then ---) is still frontmatter.
    $text = [IO.File]::ReadAllText($file.FullName).TrimStart([char]0xFEFF)
    $dir  = $file.DirectoryName
    $fm   = [regex]::Match($text, '\A---\r?\n(?:(.*?)\r?\n)?---(?:\r?\n|\z)', 'Singleline')

    # A v2 router is a page too: its frontmatter is held to the same rules.
    if ($file.Name -ceq 'index.md' -and $fm.Success -and (Test-V2 $fm.Groups[1].Value)) {
        foreach ($p in @(Get-V2Problems $fm.Groups[1].Value) + @(Get-LintProblems $fm.Groups[1].Value)) { if ($p) { $problems.Add("${rel}: $p") } }
    }

    if ($file.Name -cnotin 'index.md', 'log.md', 'AGENTS.md', 'CLAUDE.md') {
        if (-not $fm.Success) { $problems.Add("${rel}: no frontmatter"); continue }
        $front = $fm.Groups[1].Value
        $isV2 = Test-V2 $front
        if ($isV2) { foreach ($p in Get-V2Problems $front) { $problems.Add("${rel}: $p") } }
        elseif ($front -cnotmatch '(?m)^type:[ \t]*\S') { $problems.Add("${rel}: missing type") }
        foreach ($p in Get-LintProblems $front) { $problems.Add("${rel}: $p") }
        $t = [regex]::Match($front, '(?m)^type:[ \t]*(.+?)[ \t]*\r?$')
        $ctype = if ($t.Success) { $t.Groups[1].Value.Trim('"', "'") } else { '' }
        if ($ctype -ceq 'Backlog') {
            foreach ($p in Get-BacklogProblems $text) { $problems.Add("${rel}: $p") }
        } elseif ($ctype -ceq 'Reserve' -or $ctype -ceq 'ReserveArchive') {
            foreach ($p in (Get-ReserveItems $text ($ctype -ceq 'ReserveArchive')).Problems) { $problems.Add("${rel}: $p") }
        }
        foreach ($w in Get-SizeWarnings $text $front ($text.Substring($fm.Length))) { $warnings.Add("${rel}: $w") }

        $pins = [regex]::Match($front, "(?m)^${PinsKey}:\s*\{(.*)\}")
        foreach ($pair in [regex]::Matches($pins.Groups[1].Value, '(\w+):\s*"([^"]*)"')) {
            $id = $pair.Groups[1].Value
            $want = $pair.Groups[2].Value
            if (-not $versions.ContainsKey($id)) { $problems.Add("${rel}: '$id' is not in the manifest") }
            elseif ($versions[$id] -ne $want) { $problems.Add("${rel}: '$id' is $($versions[$id]) but the concept says $want") }
        }

        $files = [regex]::Match($front, '(?m)^files:\s*\[(.*)\]')
        foreach ($f in ($files.Groups[1].Value -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })) {
            if (-not (Test-Target $dir $f)) { $problems.Add("${rel}: files entry not found: $f") }
        }

        if (-not (Test-Listed (Join-Path $dir 'index.md') $file.Name)) {
            $problems.Add("${rel}: not listed in its folder's index.md")
        }

        $status = Get-FrontValue $front 'status'
        $index = Get-Index (Join-Path $dir 'index.md')
        $entry = $index.Entries[$file.Name]
        # Listed, but in a form these checks can't read: they'd silently be off.
        $isV1Line = -not $isV2 -and -not $index.IsRouter
        if ($isV1Line -and -not $entry -and (Test-Listed (Join-Path $dir 'index.md') $file.Name)) {
            $problems.Add("${rel}: index line isn't in the form * [Title]($($file.Name)) - description")
        }
        if ($entry) {
            $description = Get-FrontValue $front 'description'
            if ($isV1Line -and $entry.Description -and $description -and $entry.Description -cne $description) {
                $problems.Add("${rel}: index line differs from its description")
            }
            if (-not $isV2 -and $index.HasDisabled -and $status -ceq 'deprecated' -and $entry.Heading -cne 'Disabled') {
                $problems.Add("${rel}: deprecated, so it belongs under # Disabled in index.md")
            }
            if (-not $isV2 -and $index.HasDisabled -and $status -cne 'deprecated' -and $entry.Heading -ceq 'Disabled') {
                $problems.Add("${rel}: under # Disabled in index.md, but not deprecated")
            }
        }

        foreach ($p in Get-FootnoteProblems $front ($text.Substring($fm.Length))) { $problems.Add("${rel}: $p") }
        if (-not $env:CI -and $status -cne 'deprecated') {
            foreach ($w in Get-SourceWarnings $front $dir) { $warnings.Add("${rel}: $w") }
        }
    }

    $body = if ($fm.Success) { $text.Substring($fm.Length) } else { $text }
    foreach ($link in [regex]::Matches($body, '\]\(([^)\s]+)\)')) {
        $target = $link.Groups[1].Value
        if ($target -match '^[a-z]+:') { continue }
        if (-not (Test-Target $dir $target)) { $problems.Add("${rel}: broken link $target") }
    }
}

foreach ($sub in Get-ChildItem $bundle -Recurse -Directory) {
    $subRel = $sub.FullName.Substring($bundle.Length + 1).Replace('\', '/')
    if ("/$subRel" -cmatch '/archive/') { continue }
    $parentIndex = Join-Path $sub.Parent.FullName 'index.md'
    if (-not (Test-Listed $parentIndex "$($sub.Name)/") -and -not (Test-Listed $parentIndex "$($sub.Name)/index.md")) {
        $problems.Add("${subRel}: folder not listed in its parent's index.md")
    }
}

$warnings | ForEach-Object { "  warning: $_" }
if ($problems.Count) {
    $problems | ForEach-Object { "  $_" }
    "{0} problem(s) found." -f $problems.Count
    exit 1
}
if ($warnings.Count) { "knowledge OK, with {0} warning(s)" -f $warnings.Count } else { "knowledge OK" }
