param(
    [Parameter(Mandatory = $true)]
    [string]$InputJson,
    [string]$SpritesJson = "assets/kuromi-sprites.json",
    [string]$OutDir = "dist",
    [switch]$UpdateAssets
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
$inv = [System.Globalization.CultureInfo]::InvariantCulture

function Fmt([double]$val, [int]$decimals = 2) {
    return $val.ToString("F$decimals", $inv)
}

function Esc([string]$text) {
    if ([string]::IsNullOrEmpty($text)) { return "" }
    return [System.Security.SecurityElement]::Escape($text)
}

$raw = Get-Content -LiteralPath $InputJson -Raw -Encoding UTF8 | ConvertFrom-Json
$sprites = Get-Content -LiteralPath $SpritesJson -Raw -Encoding UTF8 | ConvertFrom-Json
$user = $raw.data.user
$calendar = $user.contributionsCollection.contributionCalendar
$weeks = @($calendar.weeks)
$totalContributions = [int]$calendar.totalContributions

$repos = @($user.repositories.nodes)
$repoCount = [int]$user.repositories.totalCount
$totalStars = 0
$langTotals = @{}

foreach ($r in $repos) {
    $totalStars += [int]$r.stargazerCount
    if ($r.languages -and $r.languages.edges) {
        foreach ($edge in $r.languages.edges) {
            $lname = [string]$edge.node.name
            $lsize = [long]$edge.size
            if (-not $langTotals.ContainsKey($lname)) {
                $langTotals[$lname] = [PSCustomObject]@{
                    Name  = $lname
                    Color = [string]$edge.node.color
                    Size  = [long]0
                }
            }
            $langTotals[$lname].Size += $lsize
        }
    }
}

$langList = @($langTotals.Values | Sort-Object -Property Size -Descending)
$totalLangBytes = [long]0
foreach ($l in $langList) { $totalLangBytes += $l.Size }
if ($totalLangBytes -le 0) { $totalLangBytes = 1 }

# Count active days and peak day
$activeDays = 0
$maxDayCount = 0
$weekStats = @()
for ($w = 0; $w -lt $weeks.Count; $w++) {
    $days = @($weeks[$w].contributionDays)
    $wSum = 0
    $minActiveRow = 7
    foreach ($d in $days) {
        $c = [int]$d.contributionCount
        $row = [int]$d.weekday
        if ($c -gt 0) {
            $activeDays++
            $wSum += $c
            if ($c -gt $maxDayCount) { $maxDayCount = $c }
            if ($row -lt $minActiveRow) { $minActiveRow = $row }
        }
    }
    $weekStats += [PSCustomObject]@{
        WeekIndex    = $w
        Total        = $wSum
        MinActiveRow = $minActiveRow
    }
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

# ==============================================================================
# 1. Generate Contribution Runner SVGs (Dark & Light) using real Kuromi sprites
# ==============================================================================
function Build-ContribSvg([string]$Theme) {
    $isDark = ($Theme -eq "dark")

    $bgCard      = if ($isDark) { "#0D1117" } else { "#FFFFFF" }
    $borderCard  = if ($isDark) { "#2A1F3D" } else { "#E4D7F5" }
    $titleCol    = if ($isDark) { "#F8FAFC" } else { "#1E1B2E" }
    $mutedCol    = if ($isDark) { "#94A3B8" } else { "#64748B" }
    $pillBg      = if ($isDark) { "#1B132B" } else { "#F5EEFF" }
    $pillStroke  = if ($isDark) { "#7C3AED" } else { "#C084FC" }
    $pillText    = if ($isDark) { "#E9D5FF" } else { "#6B21A8" }
    $trackBg     = if ($isDark) { "#1E1730" } else { "#EFE7FA" }
    $emptyStroke = if ($isDark) { "#241D36" } else { "#E2D9F0" }

    $lvlColors = if ($isDark) {
        @{
            "NONE"            = "#161B22"
            "FIRST_QUARTILE"  = "#4C1D95"
            "SECOND_QUARTILE" = "#7C3AED"
            "THIRD_QUARTILE"  = "#C084FC"
            "FOURTH_QUARTILE" = "#FF5CA8"
        }
    } else {
        @{
            "NONE"            = "#EDF0F5"
            "FIRST_QUARTILE"  = "#DDD6FE"
            "SECOND_QUARTILE" = "#A78BFA"
            "THIRD_QUARTILE"  = "#7C3AED"
            "FOURTH_QUARTILE" = "#EC4899"
        }
    }

    $gridX = 50.0
    $gridY = 66.0
    $cell  = 13.0
    $gap   = 3.5
    $pitch = $cell + $gap
    $weekCount = [Math]::Max(1, $weeks.Count)
    $denom = [Math]::Max(1, $weekCount - 1)
    $duration = 22.0

    $delayCss = New-Object System.Text.StringBuilder
    for ($w = 0; $w -lt $weekCount; $w++) {
        $pct = 2.0 + ($w / [double]$denom) * 88.0
        $delay = ($pct / 100.0) * $duration
        [void]$delayCss.AppendLine("      .w$w { animation-delay: $(Fmt $delay 2)s; }")
    }

    $jumpPoints = New-Object System.Collections.Generic.List[object]
    $jumpPoints.Add([PSCustomObject]@{ Pct = 0.0; Y = 0.0 })
    $jumpPoints.Add([PSCustomObject]@{ Pct = 2.0; Y = 0.0 })

    $lastPct = 2.0
    for ($w = 0; $w -lt $weekCount; $w++) {
        $ws = $weekStats[$w]
        if ($ws.Total -gt 0) {
            $tPeak = 2.0 + ($w / [double]$denom) * 88.0
            $tPre  = $tPeak - 0.9
            $tPost = $tPeak + 0.9
            $rowsFromBottom = 6 - $ws.MinActiveRow
            $jumpH = -18.0 - ([Math]::Min(5, $rowsFromBottom) * 6.5)

            if ($tPre -gt ($lastPct + 0.35)) {
                $jumpPoints.Add([PSCustomObject]@{ Pct = $tPre; Y = 0.0 })
                $lastPct = $tPre
            }
            if ($tPeak -gt ($lastPct + 0.25)) {
                $jumpPoints.Add([PSCustomObject]@{ Pct = $tPeak; Y = $jumpH })
                $lastPct = $tPeak
            }
            if ($tPost -lt 90.2) {
                $nextActive = ($w + 1 -lt $weekCount -and $weekStats[$w + 1].Total -gt 0)
                if (-not $nextActive) {
                    $jumpPoints.Add([PSCustomObject]@{ Pct = $tPost; Y = 0.0 })
                    $lastPct = $tPost
                }
            }
        }
    }

    if ($lastPct -lt 90.8) {
        $jumpPoints.Add([PSCustomObject]@{ Pct = 91.0; Y = 0.0 })
    }
    $jumpPoints.Add([PSCustomObject]@{ Pct = 92.6; Y = -22.0 })
    $jumpPoints.Add([PSCustomObject]@{ Pct = 94.2; Y = 0.0 })
    $jumpPoints.Add([PSCustomObject]@{ Pct = 95.6; Y = -14.0 })
    $jumpPoints.Add([PSCustomObject]@{ Pct = 97.0; Y = 0.0 })
    $jumpPoints.Add([PSCustomObject]@{ Pct = 100.0; Y = 0.0 })

    $jumpCss = New-Object System.Text.StringBuilder
    foreach ($pt in $jumpPoints) {
        [void]$jumpCss.AppendLine("        $(Fmt $pt.Pct 2)% { transform: translateY($(Fmt $pt.Y 1)px); }")
    }

    $monthNames = @("", "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec")
    $monthSvg = New-Object System.Text.StringBuilder
    $prevMonth = -1
    $lastLabelX = -100.0
    for ($w = 0; $w -lt $weekCount; $w++) {
        $daysInW = @($weeks[$w].contributionDays)
        $refDate = if ($daysInW.Count -gt 0) { [string]$daysInW[-1].date } else { [string]$weeks[$w].firstDay }
        if ($refDate.Length -ge 7) {
            $m = [int]$refDate.Substring(5, 2)
            $d = [int]$refDate.Substring(8, 2)
            $x = $gridX + $w * $pitch
            if (($w -eq 0 -or ($m -ne $prevMonth -and $d -le 10)) -and ($x - $lastLabelX) -ge 36.0 -and $w -lt ($weekCount - 2)) {
                $mLabel = $monthNames[$m]
                [void]$monthSvg.AppendLine("    <text x=`"$(Fmt $x 1)`" y=`"56`">$mLabel</text>")
                $lastLabelX = $x
                $prevMonth = $m
            } elseif ($m -ne $prevMonth) {
                $prevMonth = $m
            }
        }
    }

    $cellsSvg = New-Object System.Text.StringBuilder
    $burstSvg = New-Object System.Text.StringBuilder

    for ($w = 0; $w -lt $weekCount; $w++) {
        $days = @($weeks[$w].contributionDays)
        $x = $gridX + $w * $pitch
        $bestSparkleY = -1.0

        foreach ($day in $days) {
            $row = [int]$day.weekday
            $cnt = [int]$day.contributionCount
            $lvl = [string]$day.contributionLevel
            $y = $gridY + $row * $pitch
            $fill = if ($lvlColors.ContainsKey($lvl)) { $lvlColors[$lvl] } else { $lvlColors["NONE"] }

            if ($cnt -gt 0) {
                if ($bestSparkleY -lt 0) { $bestSparkleY = $y }
                [void]$cellsSvg.AppendLine("    <rect class=`"active-cell w$w`" x=`"$(Fmt $x 1)`" y=`"$(Fmt $y 1)`" width=`"$(Fmt $cell 1)`" height=`"$(Fmt $cell 1)`" rx=`"3`" fill=`"$fill`" />")
            } else {
                [void]$cellsSvg.AppendLine("    <rect x=`"$(Fmt $x 1)`" y=`"$(Fmt $y 1)`" width=`"$(Fmt $cell 1)`" height=`"$(Fmt $cell 1)`" rx=`"3`" fill=`"$fill`" stroke=`"$emptyStroke`" stroke-width=`"0.7`" />")
            }
        }

        if ($bestSparkleY -ge 0) {
            $sx = $x + ($cell / 2.0)
            $sy = $bestSparkleY - 4.0
            [void]$burstSvg.AppendLine("    <g transform=`"translate($(Fmt $sx 1), $(Fmt $sy 1))`"><path class=`"burst w$w`" d=`"M 0 -5 L 1.4 -1.4 L 5 0 L 1.4 1.4 L 0 5 L -1.4 1.4 L -5 0 L -1.4 -1.4 Z`" fill=`"#FF5CA8`" /></g>")
        }
    }

    # Build 8 sprite frame <image> elements from spritesheet
    $spriteImgs = New-Object System.Text.StringBuilder
    $spriteCss = New-Object System.Text.StringBuilder
    $frameCount = $sprites.runRight.Count
    $stepDur = 0.56
    $stepSlice = $stepDur / [double]$frameCount
    for ($fi = 0; $fi -lt $frameCount; $fi++) {
        $fUri = [string]$sprites.runRight[$fi]
        $fDelay = $fi * $stepSlice
        [void]$spriteCss.AppendLine("      .rf$fi { animation: runSprite $stepDur`s step-end infinite $(Fmt $fDelay 3)s; }")
        [void]$spriteImgs.AppendLine("            <image class=`"rf rf$fi`" x=`"-28`" y=`"-60`" width=`"56`" height=`"61`" href=`"$fUri`" xlink:href=`"$fUri`" />")
    }

    $endX = $gridX + ($denom * $pitch) + ($cell / 2.0)
    $startX = $gridX + ($cell / 2.0)
    $trackWidth = ($denom * $pitch) + $cell
    $totalFmt = $totalContributions.ToString("N0", $inv)

    return @"
<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 940 248" width="940" height="248" role="img" aria-label="Kuromi running across FaelSemW contribution graph">
  <defs>
    <linearGradient id="accentGrad-$Theme" x1="0%" y1="0%" x2="100%" y2="0%">
      <stop offset="0%" stop-color="#7C3AED" />
      <stop offset="50%" stop-color="#FF5CA8" />
      <stop offset="100%" stop-color="#C084FC" />
    </linearGradient>
    <linearGradient id="trailGrad-$Theme" x1="0%" y1="0%" x2="100%" y2="0%">
      <stop offset="0%" stop-color="#FF5CA8" stop-opacity="0" />
      <stop offset="100%" stop-color="#FF5CA8" stop-opacity="0.78" />
    </linearGradient>
    <clipPath id="runnerClip-$Theme">
      <rect x="4" y="4" width="932" height="240" rx="14" />
    </clipPath>
    <style>
      .active-cell {
        animation: cellFlash 22s ease-out infinite;
      }
      .burst {
        opacity: 0;
        animation: sparkleUp 22s ease-out infinite;
      }
$($delayCss.ToString().TrimEnd())

      .kuromi-move-x {
        animation: runX 22s linear infinite;
      }
      .kuromi-jump-y {
        animation: jumpY 22s ease-in-out infinite;
      }
      .rf {
        opacity: 0;
      }
$($spriteCss.ToString().TrimEnd())
      .dust-puff {
        animation: dust 0.34s ease-out infinite;
      }
      .progress-fill {
        transform-origin: 50px 204px;
        animation: barProgress 22s linear infinite;
      }

      @keyframes runSprite {
        0%, 12.49% { opacity: 1; }
        12.5%, 100% { opacity: 0; }
      }
      @keyframes cellFlash {
        0%, 100% { filter: none; }
        1.5% { fill: #FF2E93; stroke: #FFE4F2; stroke-width: 1.5; }
        10% { fill: #FF5CA8; stroke: #C084FC; stroke-width: 0.8; }
        24% { stroke: none; stroke-width: 0; }
      }
      @keyframes sparkleUp {
        0%, 100% { opacity: 0; transform: translateY(2px) scale(0.6); }
        1.2% { opacity: 1; transform: translateY(-4px) scale(1.25); }
        5.5% { opacity: 0; transform: translateY(-11px) scale(0.7); }
      }
      @keyframes runX {
        0% { transform: translateX($(Fmt $startX 1)px); opacity: 0; }
        2% { transform: translateX($(Fmt $startX 1)px); opacity: 1; }
        90% { transform: translateX($(Fmt $endX 1)px); opacity: 1; }
        97% { transform: translateX($(Fmt $endX 1)px); opacity: 1; }
        99.5%, 100% { transform: translateX($(Fmt $startX 1)px); opacity: 0; }
      }
      @keyframes jumpY {
$($jumpCss.ToString().TrimEnd())
      }
      @keyframes dust {
        0% { opacity: 0.78; transform: translateX(0px) scale(0.8); }
        100% { opacity: 0; transform: translateX(-16px) scale(1.45); }
      }
      @keyframes barProgress {
        0%, 2% { transform: scaleX(0); }
        90%, 97% { transform: scaleX(1); }
        100% { transform: scaleX(0); }
      }
    </style>
  </defs>

  <!-- Card Shell -->
  <rect x="2" y="2" width="936" height="244" rx="16" fill="$bgCard" stroke="$borderCard" stroke-width="1.6" />

  <!-- Header -->
  <g transform="translate(22, 26)">
    <g transform="translate(8, 2)">
      <ellipse cx="0" cy="-2" rx="8.5" ry="7" fill="#FF5CA8" />
      <rect x="-4.5" y="3" width="9" height="4" rx="1" fill="#FF5CA8" />
      <rect x="-2" y="5" width="1.4" height="2.5" fill="$bgCard" />
      <rect x="0.8" y="5" width="1.4" height="2.5" fill="$bgCard" />
      <circle cx="-3.2" cy="-1.5" r="1.6" fill="$bgCard" />
      <circle cx="3.2" cy="-1.5" r="1.6" fill="$bgCard" />
    </g>
    <text x="26" y="6" font-family="-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif" font-size="14.5" font-weight="800" fill="$titleCol">
      Kuromi's Contribution Run
    </text>
    <rect x="236" y="-10" width="222" height="22" rx="11" fill="$pillBg" stroke="$pillStroke" stroke-width="1" />
    <text x="347" y="5" text-anchor="middle" font-family="ui-monospace, SFMono-Regular, Menlo, Consolas, monospace" font-size="11" font-weight="700" fill="$pillText">
      $totalFmt contributions &#183; 53 weeks
    </text>
  </g>

  <!-- Color Legend -->
  <g transform="translate(766, 20)" font-family="-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, sans-serif" font-size="11" fill="$mutedCol">
    <text x="0" y="10">Less</text>
    <rect x="30" y="0" width="11" height="11" rx="2.5" fill="$($lvlColors["NONE"])" stroke="$emptyStroke" stroke-width="0.6" />
    <rect x="45" y="0" width="11" height="11" rx="2.5" fill="$($lvlColors["FIRST_QUARTILE"])" />
    <rect x="60" y="0" width="11" height="11" rx="2.5" fill="$($lvlColors["SECOND_QUARTILE"])" />
    <rect x="75" y="0" width="11" height="11" rx="2.5" fill="$($lvlColors["THIRD_QUARTILE"])" />
    <rect x="90" y="0" width="11" height="11" rx="2.5" fill="$($lvlColors["FOURTH_QUARTILE"])" />
    <text x="107" y="10">More</text>
  </g>

  <!-- Month & Weekday Labels -->
  <g font-family="-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, sans-serif" font-size="10.5" fill="$mutedCol">
$($monthSvg.ToString().TrimEnd())
    <text x="16" y="93">Mon</text>
    <text x="16" y="126">Wed</text>
    <text x="16" y="159">Fri</text>
  </g>

  <!-- Contribution Cells -->
  <g>
$($cellsSvg.ToString().TrimEnd())
  </g>

  <!-- Sparkle Bursts on Hit -->
  <g>
$($burstSvg.ToString().TrimEnd())
  </g>

  <!-- Real Sprite Kuromi Running Across Contributions -->
  <g clip-path="url(#runnerClip-$Theme)">
    <g transform="translate(0, 184)">
      <g class="kuromi-move-x">
        <g class="kuromi-jump-y">
          <path d="M -46 -12 L -20 -12" stroke="url(#trailGrad-$Theme)" stroke-width="3" stroke-linecap="round" />
          <path d="M -38 -28 L -22 -28" stroke="url(#trailGrad-$Theme)" stroke-width="2" stroke-linecap="round" />
          <circle class="dust-puff" cx="-22" cy="-5" r="3.8" fill="#C084FC" opacity="0.65" />
          <circle class="dust-puff" cx="-28" cy="-8" r="2.4" fill="#FF5CA8" opacity="0.55" />
          <g>
$($spriteImgs.ToString().TrimEnd())
          </g>
        </g>
      </g>
    </g>
  </g>

  <!-- Runner Progress Bar & Footer -->
  <rect x="50" y="204" width="$(Fmt $trackWidth 1)" height="4" rx="2" fill="$trackBg" />
  <rect class="progress-fill" x="50" y="204" width="$(Fmt $trackWidth 1)" height="4" rx="2" fill="url(#accentGrad-$Theme)" />

  <text x="50" y="228" font-family="-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, sans-serif" font-size="11" fill="$mutedCol">
    Kuromi dashes across the contribution calendar &#8212; leaping &amp; lighting up active commit weeks
  </text>
  <text x="921" y="228" text-anchor="end" font-family="ui-monospace, SFMono-Regular, Menlo, Consolas, monospace" font-size="11" font-weight="600" fill="$pillText">
    Active days: $activeDays  &#183;  Best day: $maxDayCount
  </text>
</svg>
"@
}

# ==============================================================================
# 2. Generate Self-Hosted Stats & Language DNA SVGs (Dark & Light)
# ==============================================================================
function Build-StatsSvg([string]$Theme) {
    $isDark = ($Theme -eq "dark")

    $bgCard     = if ($isDark) { "#0D1117" } else { "#FFFFFF" }
    $panelBg    = if ($isDark) { "#131022" } else { "#FAF7FF" }
    $borderCol  = if ($isDark) { "#2A1F3D" } else { "#E4D7F5" }
    $titleCol   = if ($isDark) { "#F8FAFC" } else { "#1E1B2E" }
    $mutedCol   = if ($isDark) { "#94A3B8" } else { "#64748B" }
    $valCol     = if ($isDark) { "#FBCFE8" } else { "#7C3AED" }
    $barBg      = if ($isDark) { "#1F1733" } else { "#E9D5FF" }

    $kuromiLangColors = @{
        "HLSL"       = "#FF5CA8"
        "Rust"       = "#A855F7"
        "C++"        = "#EC4899"
        "PowerShell" = "#60A5FA"
        "JavaScript" = "#FBBF24"
        "C"          = "#818CF8"
        "Python"     = "#34D399"
        "CSS"        = "#C084FC"
    }

    $topLangs = @($langList | Select-Object -First 6)
    $barWidth = 376.0
    $curX = 0.0
    $barRects = New-Object System.Text.StringBuilder
    $legendSvg = New-Object System.Text.StringBuilder

    $widths = @()
    $sumW = 0.0
    foreach ($l in $topLangs) {
        $rawW = ($l.Size / [double]$totalLangBytes) * $barWidth
        $visW = [Math]::Max(6.0, $rawW)
        $widths += $visW
        $sumW += $visW
    }
    $scale = if ($sumW -gt 0) { $barWidth / $sumW } else { 1.0 }

    for ($i = 0; $i -lt $topLangs.Count; $i++) {
        $l = $topLangs[$i]
        $w = $widths[$i] * $scale
        $col = if ($kuromiLangColors.ContainsKey($l.Name)) { $kuromiLangColors[$l.Name] } elseif ($l.Color) { $l.Color } else { "#C084FC" }
        [void]$barRects.AppendLine("      <rect x=`"$(Fmt $curX 2)`" y=`"0`" width=`"$(Fmt ($w + 0.5) 2)`" height=`"12`" fill=`"$col`" />")
        $curX += $w

        $pct = ($l.Size / [double]$totalLangBytes) * 100.0
        $pctStr = if ($pct -lt 0.1 -and $pct -gt 0) { "$(Fmt $pct 2)%" } else { "$(Fmt $pct 1)%" }

        $colIdx = $i % 2
        $rowIdx = [Math]::Floor($i / 2)
        $lx = $colIdx * 192
        $ly = 112 + ($rowIdx * 24)
        $lnameEsc = Esc $l.Name
        [void]$legendSvg.AppendLine("    <g transform=`"translate($lx, $ly)`">")
        [void]$legendSvg.AppendLine("      <circle cx=`"5`" cy=`"-4`" r=`"4.5`" fill=`"$col`" />")
        [void]$legendSvg.AppendLine("      <text x=`"16`" y=`"0`" font-family=`"-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, sans-serif`" font-size=`"12`" font-weight=`"600`" fill=`"$titleCol`">$lnameEsc</text>")
        [void]$legendSvg.AppendLine("      <text x=`"176`" y=`"0`" text-anchor=`"end`" font-family=`"ui-monospace, SFMono-Regular, Menlo, Consolas, monospace`" font-size=`"11.5`" fill=`"$mutedCol`">$pctStr</text>")
        [void]$legendSvg.AppendLine("    </g>")
    }

    $totalContribFmt = $totalContributions.ToString("N0", $inv)

    return @"
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 900 212" width="900" height="212" role="img" aria-label="FaelSemW GitHub Stats and Language Breakdown">
  <defs>
    <clipPath id="barClip-$Theme">
      <rect x="0" y="0" width="376" height="12" rx="6" />
    </clipPath>
    <linearGradient id="headLine-$Theme" x1="0%" y1="0%" x2="100%" y2="0%">
      <stop offset="0%" stop-color="#FF5CA8" />
      <stop offset="100%" stop-color="#7C3AED" />
    </linearGradient>
    <style>
      .stat-pulse { animation: sPulse 2.6s ease-in-out infinite; }
      @keyframes sPulse {
        0%, 100% { opacity: 0.75; }
        50% { opacity: 1; }
      }
    </style>
  </defs>

  <rect x="2" y="2" width="896" height="208" rx="16" fill="$bgCard" stroke="$borderCol" stroke-width="1.6" />

  <rect x="18" y="18" width="420" height="176" rx="12" fill="$panelBg" stroke="$borderCol" stroke-width="1" />
  <g transform="translate(38, 44)">
    <text x="0" y="0" font-family="-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, sans-serif" font-size="14.5" font-weight="800" fill="$titleCol">
      GitHub Telemetry
    </text>
    <rect x="0" y="10" width="126" height="2.5" rx="1.25" fill="url(#headLine-$Theme)" />

    <g transform="translate(0, 38)" font-family="-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, sans-serif" font-size="13">
      <circle class="stat-pulse" cx="5" cy="-4" r="3.5" fill="#FF5CA8" />
      <text x="18" y="0" fill="$mutedCol">Public Repositories</text>
      <text x="378" y="0" text-anchor="end" font-family="ui-monospace, SFMono-Regular, Menlo, Consolas, monospace" font-weight="700" fill="$valCol">$repoCount</text>

      <circle class="stat-pulse" cx="5" cy="24" r="3.5" fill="#A855F7" />
      <text x="18" y="28" fill="$mutedCol">Total Stars Earned</text>
      <text x="378" y="28" text-anchor="end" font-family="ui-monospace, SFMono-Regular, Menlo, Consolas, monospace" font-weight="700" fill="$valCol">$totalStars</text>

      <circle class="stat-pulse" cx="5" cy="52" r="3.5" fill="#C084FC" />
      <text x="18" y="56" fill="$mutedCol">Contributions (Last Year)</text>
      <text x="378" y="56" text-anchor="end" font-family="ui-monospace, SFMono-Regular, Menlo, Consolas, monospace" font-weight="700" fill="$valCol">$totalContribFmt</text>

      <circle class="stat-pulse" cx="5" cy="80" r="3.5" fill="#FF5CA8" />
      <text x="18" y="84" fill="$mutedCol">Core Focus</text>
      <text x="378" y="84" text-anchor="end" font-family="ui-monospace, SFMono-Regular, Menlo, Consolas, monospace" font-size="12" font-weight="700" fill="$titleCol">D3D12 &#183; HLSL &#183; Rust</text>
    </g>
  </g>

  <rect x="454" y="18" width="428" height="176" rx="12" fill="$panelBg" stroke="$borderCol" stroke-width="1" />
  <g transform="translate(476, 44)">
    <text x="0" y="0" font-family="-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, sans-serif" font-size="14.5" font-weight="800" fill="$titleCol">
      Public Code DNA
    </text>
    <text x="382" y="0" text-anchor="end" font-family="ui-monospace, SFMono-Regular, Menlo, Consolas, monospace" font-size="11" fill="$mutedCol">
      by repo bytes
    </text>
    <rect x="0" y="10" width="126" height="2.5" rx="1.25" fill="url(#headLine-$Theme)" />

    <g transform="translate(0, 34)">
      <rect x="0" y="0" width="376" height="12" rx="6" fill="$barBg" />
      <g clip-path="url(#barClip-$Theme)">
$($barRects.ToString().TrimEnd())
      </g>
    </g>

    <g transform="translate(0, -34)">
$($legendSvg.ToString().TrimEnd())
    </g>
  </g>
</svg>
"@
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText((Join-Path $OutDir "kuromi-contrib-dark.svg"),  (Build-ContribSvg "dark"),  $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $OutDir "kuromi-contrib-light.svg"), (Build-ContribSvg "light"), $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $OutDir "kuromi-stats-dark.svg"),    (Build-StatsSvg "dark"),    $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $OutDir "kuromi-stats-light.svg"),   (Build-StatsSvg "light"),   $utf8NoBom)

# ==============================================================================
# 3. Optionally refresh static Banner & Coffee SVGs using real Kuromi sprites
# ==============================================================================
if ($UpdateAssets) {
    $bIdle  = [string]$sprites.banner.idle
    $bBlink = [string]$sprites.banner.blink
    $bWave1 = [string]$sprites.banner.wave1
    $bWave2 = [string]$sprites.banner.wave2
    $cWink  = [string]$sprites.coffeeWink

    $bannerSvg = @"
<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 900 240" width="900" height="240" role="img" aria-label="Rafael Sem W - FaelSemW Kuromi Banner">
  <defs>
    <linearGradient id="bgGrad" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#090710" />
      <stop offset="55%" stop-color="#140D24" />
      <stop offset="100%" stop-color="#1E1132" />
    </linearGradient>
    <linearGradient id="borderGrad" x1="0%" y1="0%" x2="100%" y2="0%">
      <stop offset="0%" stop-color="#7C3AED" />
      <stop offset="50%" stop-color="#FF5CA8" />
      <stop offset="100%" stop-color="#A855F7" />
    </linearGradient>
    <radialGradient id="auraGrad" cx="50%" cy="50%" r="50%">
      <stop offset="0%" stop-color="#A855F7" stop-opacity="0.46" />
      <stop offset="60%" stop-color="#FF5CA8" stop-opacity="0.16" />
      <stop offset="100%" stop-color="#090710" stop-opacity="0" />
    </radialGradient>
    <linearGradient id="lineShimmer" x1="0%" y1="0%" x2="100%" y2="0%">
      <stop offset="0%" stop-color="#7C3AED" stop-opacity="0.2" />
      <stop offset="45%" stop-color="#FF5CA8" stop-opacity="1" />
      <stop offset="70%" stop-color="#C084FC" stop-opacity="1" />
      <stop offset="100%" stop-color="#7C3AED" stop-opacity="0.2" />
    </linearGradient>
    <pattern id="gridPattern" width="28" height="28" patternUnits="userSpaceOnUse">
      <path d="M 28 0 L 0 0 0 28" fill="none" stroke="#A855F7" stroke-width="0.6" stroke-opacity="0.11" />
    </pattern>
    <filter id="pinkGlow" x="-30%" y="-30%" width="160%" height="160%">
      <feGaussianBlur stdDeviation="3.5" result="blur" />
      <feMerge>
        <feMergeNode in="blur" />
        <feMergeNode in="SourceGraphic" />
      </feMerge>
    </filter>
    <style>
      .kuromi-float { animation: floatY 3.4s ease-in-out infinite; }
      .pose-idle  { animation: pIdle  4.8s step-end infinite; }
      .pose-wave1 { animation: pWave1 4.8s step-end infinite; }
      .pose-wave2 { animation: pWave2 4.8s step-end infinite; }
      .pose-blink { animation: pBlink 4.8s step-end infinite; }
      .star-1 { animation: twinkle 2.4s ease-in-out infinite; transform-origin: 54px 58px; }
      .star-2 { animation: twinkle 3.1s ease-in-out infinite 0.7s; transform-origin: 212px 62px; }
      .star-3 { animation: twinkle 2.8s ease-in-out infinite 1.3s; transform-origin: 836px 52px; }
      .star-4 { animation: twinkle 3.5s ease-in-out infinite 0.4s; transform-origin: 864px 146px; }
      .pulse-dot { animation: pulseDot 1.8s ease-in-out infinite; }

      @keyframes floatY {
        0%, 100% { transform: translateY(0px); }
        50% { transform: translateY(-4px); }
      }
      @keyframes pIdle {
        0%, 24.99% { opacity: 1; }
        25%, 54.99% { opacity: 0; }
        55%, 74.99% { opacity: 1; }
        75%, 82.99% { opacity: 0; }
        83%, 100% { opacity: 1; }
      }
      @keyframes pWave1 {
        0%, 24.99% { opacity: 0; }
        25%, 34.99% { opacity: 1; }
        35%, 44.99% { opacity: 0; }
        45%, 54.99% { opacity: 1; }
        55%, 100% { opacity: 0; }
      }
      @keyframes pWave2 {
        0%, 34.99% { opacity: 0; }
        35%, 44.99% { opacity: 1; }
        45%, 100% { opacity: 0; }
      }
      @keyframes pBlink {
        0%, 74.99% { opacity: 0; }
        75%, 82.99% { opacity: 1; }
        83%, 100% { opacity: 0; }
      }
      @keyframes twinkle {
        0%, 100% { opacity: 0.35; transform: scale(0.8); }
        50% { opacity: 1; transform: scale(1.18); }
      }
      @keyframes pulseDot {
        0%, 100% { opacity: 0.55; }
        50% { opacity: 1; }
      }
    </style>
  </defs>

  <rect x="2" y="2" width="896" height="236" rx="18" fill="url(#bgGrad)" stroke="url(#borderGrad)" stroke-width="2" />
  <rect x="4" y="4" width="892" height="232" rx="16" fill="url(#gridPattern)" />

  <circle cx="132" cy="126" r="96" fill="url(#auraGrad)" />

  <path class="star-1" d="M 54 46 L 57 55 L 66 58 L 57 61 L 54 70 L 51 61 L 42 58 L 51 55 Z" fill="#FF5CA8" />
  <path class="star-2" d="M 212 52 L 214.5 59.5 L 222 62 L 214.5 64.5 L 212 72 L 209.5 64.5 L 202 62 L 209.5 59.5 Z" fill="#C084FC" />
  <path class="star-3" d="M 836 42 L 838.5 49.5 L 846 52 L 838.5 54.5 L 836 62 L 833.5 54.5 L 826 52 L 833.5 49.5 Z" fill="#FF5CA8" />
  <path class="star-4" d="M 864 138 L 866 144 L 872 146 L 866 148 L 864 154 L 862 148 L 856 146 L 862 144 Z" fill="#C084FC" />
  <circle cx="228" cy="176" r="2.5" fill="#FF5CA8" opacity="0.65" />
  <circle cx="44" cy="168" r="2" fill="#A855F7" opacity="0.7" />
  <circle cx="810" cy="72" r="2" fill="#E879F9" opacity="0.6" />

  <!-- Real Kuromi Animated Sprite (waving & blinking!) -->
  <g class="kuromi-float">
    <ellipse cx="132" cy="198" rx="36" ry="6" fill="#000000" opacity="0.45" />
    <image class="pose-idle"  x="56" y="34" width="152" height="164" href="$bIdle"  xlink:href="$bIdle"  />
    <image class="pose-wave1" x="56" y="34" width="152" height="164" href="$bWave1" xlink:href="$bWave1" />
    <image class="pose-wave2" x="56" y="34" width="152" height="164" href="$bWave2" xlink:href="$bWave2" />
    <image class="pose-blink" x="56" y="34" width="152" height="164" href="$bBlink" xlink:href="$bBlink" />
  </g>

  <g transform="translate(262, 46)">
    <rect x="0" y="0" width="356" height="24" rx="12" fill="#1F1633" stroke="#7C3AED" stroke-width="1" stroke-opacity="0.7" />
    <circle class="pulse-dot" cx="14" cy="12" r="4" fill="#FF5CA8" filter="url(#pinkGlow)" />
    <text x="26" y="16" font-family="ui-monospace, SFMono-Regular, Menlo, Consolas, monospace" font-size="11.5" font-weight="600" fill="#E9D5FF" letter-spacing="0.8">
      FAELSEMW // GRAPHICS &#183; SHADERS &#183; NATIVE APPS
    </text>

    <text x="0" y="68" font-family="-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif" font-size="40" font-weight="800" fill="#F8FAFC" letter-spacing="-0.6">
      Rafael Sem W
    </text>
    <rect x="274" y="42" width="112" height="28" rx="8" fill="#2A1B42" stroke="#FF5CA8" stroke-width="1.2" />
    <text x="330" y="60.5" text-anchor="middle" font-family="ui-monospace, SFMono-Regular, Menlo, Consolas, monospace" font-size="13.5" font-weight="700" fill="#FF85C8">
      @FaelSemW
    </text>

    <text x="0" y="98" font-family="-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif" font-size="14.5" font-weight="500" fill="#CBD5E1">
      Direct3D 12 compatibility layers, HLSL shader pipelines &amp; native Rust/Tauri apps.
    </text>

    <rect x="0" y="116" width="586" height="2.5" rx="1.25" fill="url(#lineShimmer)" />

    <g transform="translate(0, 134)" font-family="ui-monospace, SFMono-Regular, Menlo, Consolas, monospace" font-size="12" font-weight="700">
      <rect x="0" y="0" width="116" height="28" rx="8" fill="#181228" stroke="#A855F7" stroke-width="1.2" />
      <text x="58" y="18" text-anchor="middle" fill="#E9D5FF">HLSL / DX12</text>

      <rect x="126" y="0" width="76" height="28" rx="8" fill="#181228" stroke="#FF5CA8" stroke-width="1.2" />
      <text x="164" y="18" text-anchor="middle" fill="#FF9AD0">Rust</text>

      <rect x="212" y="0" width="102" height="28" rx="8" fill="#181228" stroke="#A855F7" stroke-width="1.2" />
      <text x="263" y="18" text-anchor="middle" fill="#E9D5FF">Tauri v2</text>

      <rect x="324" y="0" width="96" height="28" rx="8" fill="#181228" stroke="#7C3AED" stroke-width="1.2" />
      <text x="372" y="18" text-anchor="middle" fill="#DDD6FE">C / C++</text>

      <rect x="430" y="0" width="156" height="28" rx="8" fill="#211430" stroke="#FF5CA8" stroke-width="1" stroke-dasharray="3 2" />
      <text x="508" y="18" text-anchor="middle" fill="#FBCFE8">JavaScript &#183; PS1</text>
    </g>
  </g>
</svg>
"@

    $coffeeSvg = @"
<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 880 132" width="880" height="132" role="img" aria-label="Buy Me a Coffee - Rafael Sem W">
  <defs>
    <linearGradient id="coffeeBg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#110C1D" />
      <stop offset="60%" stop-color="#1B122E" />
      <stop offset="100%" stop-color="#281438" />
    </linearGradient>
    <linearGradient id="coffeeBorder" x1="0%" y1="0%" x2="100%" y2="0%">
      <stop offset="0%" stop-color="#FF5CA8" />
      <stop offset="50%" stop-color="#FBBF24" />
      <stop offset="100%" stop-color="#A855F7" />
    </linearGradient>
    <linearGradient id="btnGrad" x1="0%" y1="0%" x2="100%" y2="0%">
      <stop offset="0%" stop-color="#FF5CA8" />
      <stop offset="100%" stop-color="#9333EA" />
    </linearGradient>
    <style>
      .steam1 { animation: steamRise 2.4s ease-in-out infinite; }
      .steam2 { animation: steamRise 2.4s ease-in-out infinite 0.8s; }
      .heart-bob { animation: heartBob 2.2s ease-in-out infinite; }
      .mug-bob { animation: mugBob 2.8s ease-in-out infinite; }
      @keyframes steamRise {
        0% { opacity: 0; transform: translateY(4px); }
        40% { opacity: 0.85; }
        100% { opacity: 0; transform: translateY(-10px); }
      }
      @keyframes heartBob {
        0%, 100% { transform: translateY(0px) scale(1); }
        50% { transform: translateY(-4px) scale(1.1); }
      }
      @keyframes mugBob {
        0%, 100% { transform: translateY(0px); }
        50% { transform: translateY(-2.5px); }
      }
    </style>
  </defs>

  <rect x="2" y="2" width="876" height="128" rx="16" fill="url(#coffeeBg)" stroke="url(#coffeeBorder)" stroke-width="2" />

  <g transform="translate(22, 8)">
    <circle cx="52" cy="58" r="46" fill="#A855F7" opacity="0.16" />
    <image x="2" y="2" width="104" height="113" href="$cWink" xlink:href="$cWink" />
    <g transform="translate(88, 66)">
      <g class="mug-bob">
        <path class="steam1" d="M 12 -6 Q 9 -12 13 -17" fill="none" stroke="#FDE68A" stroke-width="2" stroke-linecap="round" />
        <path class="steam2" d="M 22 -7 Q 25 -13 21 -18" fill="none" stroke="#FF85C8" stroke-width="2" stroke-linecap="round" />
        <rect x="2" y="0" width="28" height="24" rx="5.5" fill="#FFDD00" stroke="#14111F" stroke-width="2" />
        <path d="M 30 5 Q 37 5 37 12 Q 37 18 30 18" fill="none" stroke="#FFDD00" stroke-width="3" stroke-linecap="round" />
        <path d="M 6 4 L 26 4" stroke="#78350F" stroke-width="2.6" stroke-linecap="round" />
        <path d="M 16 17 C 13 14.5, 10.5 12.5, 10.5 10.3 C 10.5 8.8, 11.7 7.8, 13.1 7.8 C 14.2 7.8, 15.2 8.5, 16 9.6 C 16.8 8.5, 17.8 7.8, 18.9 7.8 C 20.3 7.8, 21.5 8.8, 21.5 10.3 C 21.5 12.5, 19 14.5, 16 17 Z" fill="#FF5CA8" />
      </g>
    </g>
    <path class="heart-bob" d="M 108 26 C 105 23, 102 21, 102 18.5 C 102 16.8, 103.3 15.5, 105 15.5 C 106.2 15.5, 107.3 16.3, 108 17.4 C 108.7 16.3, 109.8 15.5, 111 15.5 C 112.7 15.5, 114 16.8, 114 18.5 C 114 21, 111 23, 108 26 Z" fill="#FF5CA8" />
  </g>

  <g transform="translate(166, 36)">
    <text x="0" y="16" font-family="ui-monospace, SFMono-Regular, Menlo, Consolas, monospace" font-size="11" font-weight="700" fill="#FBBF24" letter-spacing="1.1">
      SUPPORT OPEN-SOURCE WORK
    </text>
    <text x="0" y="44" font-family="-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif" font-size="22" font-weight="800" fill="#F8FAFC">
      Fuel Late-Night Shaders &amp; Native Releases
    </text>
    <text x="0" y="68" font-family="-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif" font-size="13" fill="#CBD5E1">
      Enjoying Rafx-Nvidia, Rafx-AMD, or cartinha-ios? Buy me a coffee!
    </text>
  </g>

  <g transform="translate(634, 44)">
    <rect x="0" y="0" width="220" height="44" rx="12" fill="url(#btnGrad)" />
    <text x="110" y="27" text-anchor="middle" font-family="-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif" font-size="14.5" font-weight="800" fill="#FFFFFF">
      Buy Me a Coffee  &#8594;
    </text>
  </g>
</svg>
"@

    $assetsDir = Join-Path (Split-Path $SpritesJson -Parent) "."
    [System.IO.File]::WriteAllText((Join-Path $assetsDir "kuromi-banner.svg"), $bannerSvg, $utf8NoBom)
    [System.IO.File]::WriteAllText((Join-Path $assetsDir "kuromi-coffee.svg"), $coffeeSvg, $utf8NoBom)
}

Write-Host "Generated Kuromi SVGs in $OutDir (contributions=$totalContributions, repos=$repoCount, stars=$totalStars)"
