param(
    [Parameter(Mandatory = $true)]
    [string]$InputJson,
    [string]$OutDir = "dist"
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
# 1. Generate Contribution Runner SVGs (Dark & Light)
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

    # Kuromi Goth-Neon Contribution Ramp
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
    $pitch = $cell + $gap # 16.5
    $weekCount = [Math]::Max(1, $weeks.Count)
    $denom = [Math]::Max(1, $weekCount - 1)
    $duration = 22.0

    # Week delay CSS classes (.w0 .. .w52)
    $delayCss = New-Object System.Text.StringBuilder
    for ($w = 0; $w -lt $weekCount; $w++) {
        $pct = 2.0 + ($w / [double]$denom) * 88.0
        $delay = ($pct / 100.0) * $duration
        [void]$delayCss.AppendLine("      .w$w { animation-delay: $(Fmt $delay 2)s; }")
    }

    # Build dynamic jump keyframes for Kuromi along active weeks
    # Deduplicate/smooth keyframes so percentages are strictly increasing
    $jumpPoints = New-Object System.Collections.Generic.List[object]
    $jumpPoints.Add([PSCustomObject]@{ Pct = 0.0;  Y = 0.0 })
    $jumpPoints.Add([PSCustomObject]@{ Pct = 2.0;  Y = 0.0 })

    $lastPct = 2.0
    for ($w = 0; $w -lt $weekCount; $w++) {
        $ws = $weekStats[$w]
        if ($ws.Total -gt 0) {
            $tPeak = 2.0 + ($w / [double]$denom) * 88.0
            $tPre  = $tPeak - 0.9
            $tPost = $tPeak + 0.9
            # Jump higher when commits appear higher in the column (weekday 0 is top)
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
                # Only land back down if next week isn't immediately active too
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

    # Month labels (inspect last day of week so partial Dec 28..Jan 3 week displays as Jan)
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

    # Grid Cells + Sparkle Pop Markers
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

    $endX = $gridX + ($denom * $pitch) + ($cell / 2.0)
    $startX = $gridX + ($cell / 2.0)
    $trackWidth = ($denom * $pitch) + $cell
    $totalFmt = $totalContributions.ToString("N0", $inv)

    return @"
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 940 248" width="940" height="248" role="img" aria-label="Kuromi running across FaelSemW contribution graph">
  <defs>
    <linearGradient id="accentGrad-$Theme" x1="0%" y1="0%" x2="100%" y2="0%">
      <stop offset="0%" stop-color="#7C3AED" />
      <stop offset="50%" stop-color="#FF5CA8" />
      <stop offset="100%" stop-color="#C084FC" />
    </linearGradient>
    <linearGradient id="trailGrad-$Theme" x1="0%" y1="0%" x2="100%" y2="0%">
      <stop offset="0%" stop-color="#FF5CA8" stop-opacity="0" />
      <stop offset="100%" stop-color="#FF5CA8" stop-opacity="0.75" />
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
      .kuromi-bob {
        animation: strideBob 0.34s ease-in-out infinite;
      }
      .leg-f {
        transform-origin: 2px -12px;
        animation: legFront 0.34s ease-in-out infinite alternate;
      }
      .leg-b {
        transform-origin: -2px -12px;
        animation: legBack 0.34s ease-in-out infinite alternate;
      }
      .arm-f {
        transform-origin: 2px -22px;
        animation: armFront 0.34s ease-in-out infinite alternate;
      }
      .arm-b {
        transform-origin: -3px -22px;
        animation: armBack 0.34s ease-in-out infinite alternate;
      }
      .ear-bounce {
        transform-origin: 0px -8px;
        animation: earBounce 0.34s ease-in-out infinite alternate;
      }
      .tail-sprint {
        transform-origin: -8px -14px;
        animation: tailSprint 0.28s ease-in-out infinite alternate;
      }
      .dust-puff {
        animation: dust 0.34s ease-out infinite;
      }
      .progress-fill {
        transform-origin: 50px 204px;
        animation: barProgress 22s linear infinite;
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
      @keyframes strideBob {
        0%, 100% { transform: translateY(0px); }
        50% { transform: translateY(-2.5px); }
      }
      @keyframes legFront {
        0% { transform: rotate(-30deg); }
        100% { transform: rotate(32deg); }
      }
      @keyframes legBack {
        0% { transform: rotate(32deg); }
        100% { transform: rotate(-30deg); }
      }
      @keyframes armFront {
        0% { transform: rotate(26deg); }
        100% { transform: rotate(-28deg); }
      }
      @keyframes armBack {
        0% { transform: rotate(-26deg); }
        100% { transform: rotate(26deg); }
      }
      @keyframes earBounce {
        0% { transform: rotate(-5deg); }
        100% { transform: rotate(4deg); }
      }
      @keyframes tailSprint {
        0% { transform: rotate(-12deg); }
        100% { transform: rotate(14deg); }
      }
      @keyframes dust {
        0% { opacity: 0.75; transform: translateX(0px) scale(0.8); }
        100% { opacity: 0; transform: translateX(-14px) scale(1.4); }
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
    <!-- Mini Kuromi Skull Icon -->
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

  <!-- Animated Running Kuromi (feet aligned at y=184, sprints left -> right across all 53 weeks) -->
  <g clip-path="url(#runnerClip-$Theme)">
    <g transform="translate(0, 184)">
      <g class="kuromi-move-x">
        <g class="kuromi-jump-y">
          <g class="kuromi-bob">
            <g transform="scale(1.16)">
          <!-- Speed comet trail + dust puffs -->
          <path d="M -38 -10 L -14 -10" stroke="url(#trailGrad-$Theme)" stroke-width="3" stroke-linecap="round" />
          <path d="M -32 -22 L -16 -22" stroke="url(#trailGrad-$Theme)" stroke-width="2" stroke-linecap="round" />
          <circle class="dust-puff" cx="-16" cy="-4" r="3.5" fill="#C084FC" opacity="0.6" />
          <circle class="dust-puff" cx="-22" cy="-7" r="2.2" fill="#FF5CA8" opacity="0.5" />

          <!-- Devil Tail -->
          <g class="tail-sprint">
            <path d="M -6 -14 Q -17 -16 -20 -25" fill="none" stroke="#181326" stroke-width="2.8" stroke-linecap="round" />
            <polygon points="-21,-29 -25,-22 -16,-23" fill="#181326" stroke="#3B2D5E" stroke-width="0.6" />
          </g>

          <!-- Back Arm -->
          <g class="arm-b">
            <ellipse cx="-5" cy="-16" rx="4.2" ry="3.2" fill="#FFFDF9" stroke="#181326" stroke-width="1.6" />
          </g>

          <!-- Back Leg -->
          <g class="leg-b">
            <ellipse cx="-3" cy="-5" rx="4.5" ry="5.5" fill="#FFFDF9" stroke="#181326" stroke-width="1.8" />
          </g>

          <!-- Body -->
          <path d="M -7 -22 Q -9 -10 -3 -8 L 5 -8 Q 10 -10 8 -22 Z" fill="#FFFDF9" stroke="#181326" stroke-width="1.8" />

          <!-- Front Leg -->
          <g class="leg-f">
            <ellipse cx="3" cy="-5" rx="4.8" ry="5.5" fill="#FFFDF9" stroke="#181326" stroke-width="1.8" />
          </g>

          <!-- Front Arm -->
          <g class="arm-f">
            <ellipse cx="6" cy="-16" rx="4.2" ry="3.2" fill="#FFFDF9" stroke="#181326" stroke-width="1.6" />
          </g>

          <!-- Leaning Sprint Head & Hood -->
          <g transform="translate(1, -31) rotate(6)">
            <!-- Jester Collar -->
            <path d="M -11 7 L -6 12 L 0 8 L 6 12 L 11 7 Z" fill="#181326" stroke="#3B2D5E" stroke-width="1" />
            <circle cx="-6" cy="12" r="2" fill="#FF5CA8" />
            <circle cx="0" cy="10" r="2" fill="#FF5CA8" />
            <circle cx="6" cy="12" r="2" fill="#FF5CA8" />

            <!-- Jester Ears (tilted slightly back in sprint wind!) -->
            <g class="ear-bounce">
              <path d="M -4 -8 Q -18 -24 -16 -29 Q -5 -23 2 -10 Z" fill="#181326" stroke="#3B2D5E" stroke-width="1.1" />
              <circle cx="-16.5" cy="-29.5" r="3.4" fill="#FF5CA8" stroke="#181326" stroke-width="1" />
              <path d="M 4 -8 Q 10 -25 7 -29 Q -1 -22 -1 -9 Z" fill="#181326" stroke="#3B2D5E" stroke-width="1.1" />
              <circle cx="7.5" cy="-29.5" r="3.4" fill="#FF5CA8" stroke="#181326" stroke-width="1" />
            </g>

            <!-- Hood -->
            <ellipse cx="0" cy="-2" rx="16.5" ry="14" fill="#181326" stroke="#3B2D5E" stroke-width="1.2" />

            <!-- White Face (shifted right for 3/4 running profile) -->
            <path d="M -9 1 C -9 -6, -1 -7, 4 -4 C 10 -7, 15 -4, 15 2 C 15 9, 9 11, 2 11 C -5 11, -9 8, -9 1 Z" fill="#FFFDF9" stroke="#181326" stroke-width="1.4" />

            <!-- Pink Skull Emblem on Hood -->
            <g transform="translate(3, -10.5)">
              <ellipse cx="0" cy="-1" rx="4.2" ry="3.3" fill="#FF5CA8" />
              <rect x="-2" y="1.5" width="4" height="2" rx="0.6" fill="#FF5CA8" />
              <circle cx="-1.5" cy="-0.8" r="0.9" fill="#181326" />
              <circle cx="1.5" cy="-0.8" r="0.9" fill="#181326" />
            </g>

            <!-- Eyes (facing right) -->
            <ellipse cx="1.5" cy="2.2" rx="2" ry="2.7" fill="#14111F" />
            <circle cx="2" cy="1.2" r="0.8" fill="#FFFFFF" />
            <path d="M -1.5 -0.2 L 3.5 -0.6" stroke="#14111F" stroke-width="1.2" stroke-linecap="round" />

            <ellipse cx="10.5" cy="2.2" rx="1.9" ry="2.7" fill="#14111F" />
            <circle cx="11" cy="1.2" r="0.8" fill="#FFFFFF" />
            <path d="M 8.5 -0.6 L 13 0.2" stroke="#14111F" stroke-width="1.2" stroke-linecap="round" />

            <!-- Blush & Cheeky Smile -->
            <ellipse cx="-2" cy="5.2" rx="2" ry="1.1" fill="#FF7EC3" opacity="0.65" />
            <ellipse cx="12.5" cy="5.2" rx="1.8" ry="1.1" fill="#FF7EC3" opacity="0.65" />
            <path d="M 4 6.2 Q 6.2 8 8.2 6" fill="none" stroke="#14111F" stroke-width="1.2" stroke-linecap="round" />
          </g>
            </g>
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

    # Distinct Kuromi-harmonized palette for languages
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

    # Build stacked bar + top 6 legend items
    $topLangs = @($langList | Select-Object -First 6)
    $barWidth = 376.0
    $curX = 0.0
    $barRects = New-Object System.Text.StringBuilder
    $legendSvg = New-Object System.Text.StringBuilder

    # Allocate minimum visible sliver (4px) for tiny languages in the stacked bar, scaled nicely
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

  <!-- Left Panel: GitHub Telemetry -->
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

  <!-- Right Panel: Public Code DNA -->
  <rect x="454" y="18" width="428" height="176" rx="12" fill="$panelBg" stroke="$borderCol" stroke-width="1" />
  <g transform="translate(476, 44)">
    <text x="0" y="0" font-family="-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, sans-serif" font-size="14.5" font-weight="800" fill="$titleCol">
      Public Code DNA
    </text>
    <text x="382" y="0" text-anchor="end" font-family="ui-monospace, SFMono-Regular, Menlo, Consolas, monospace" font-size="11" fill="$mutedCol">
      by repo bytes
    </text>
    <rect x="0" y="10" width="126" height="2.5" rx="1.25" fill="url(#headLine-$Theme)" />

    <!-- Stacked Language Bar -->
    <g transform="translate(0, 34)">
      <rect x="0" y="0" width="376" height="12" rx="6" fill="$barBg" />
      <g clip-path="url(#barClip-$Theme)">
$($barRects.ToString().TrimEnd())
      </g>
    </g>

    <!-- Language Legend (2x3 grid) -->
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

Write-Host "Generated Kuromi SVGs in $OutDir (contributions=$totalContributions, repos=$repoCount, stars=$totalStars)"
