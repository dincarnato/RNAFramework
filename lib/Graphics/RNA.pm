package Graphics::RNA;

##
# Note: Secondary structure layouts ported from RFview.js. The Radiate layout
#       derives from Yann Ponty's VARNA (https://github.com/yannponty/VARNA);
#       the NAView layout from Ivo Hofacker's adaptation of the Bruccoleri &
#       Heinrich algorithm (https://github.com/ViennaRNA/RNAcode/blob/master/librna/naview.c);
#       the Extended Radiate layout extends Radiate by stretching the exterior
#       loop between colliding helices
##

use strict;
use POSIX qw(ceil);

use Core::Mathematics;
use Core::Utils;
use Data::IO::XML;
use Data::Sequence::Utils;
use Data::XML;
use Graphics::RNA::Utils;
use RNA::Utils;

use base qw(Core::Base);

use constant BP_OFFSET => 2.8; # Distance between the two lines of a GC bond
use constant BOND_DOT_RADIUS => 4.5;
use constant BACKBONE_WIDTH => 1.3;    
use constant STRETCHED_BACKBONE_WIDTH => 3.9; # Stretched exterior loop segments (Extended Radiate)
use constant BOND_WIDTH => 1.43;       
use constant BASE_STROKE_WIDTH => 1.3; 
use constant CONTRAST_LIMIT => 0.5; # Luminance above which base letters are drawn dark rather than light
use constant BASE_FONT_SIZE => 1.3;  # Multiple of the base radius
use constant BASE_FONT_BASELINE => 0.334; # Multiple of the font size
use constant LEGEND_BAR_WIDTH => 110;
use constant LEGEND_SWATCH => 14;
use constant LEGEND_TITLE_SIZE => 13;
use constant LEGEND_LABEL_SIZE => 11;
use constant LEGEND_GAP => 4; # Between discrete swatches
use constant LEGEND_PAD => 6; # Between a swatch and its label
use constant LEGEND_MARGIN => 16; # Gap between the structure and the legend
use constant LEGEND_CHAR_WIDTH => 0.6;
use constant LEGEND_TITLE_CHAR_WIDTH => 0.58;
use constant PK_MAX_BULGE => 6; # Largest bulge (unpaired bases on one side) a pseudoknot stem may span
use constant PK_ARC_BEND => 0.35; # Distance of the arc control point from the chord, as a fraction of the chord
use constant PK_GRID => 30; # Cells per side of the occupancy grid used to choose the side arcs bend to
use constant PK_COLOR => "#1f2328"; # Arc color when there is a single pseudoknot

my @pkPalette = ("#e05c3a", "#3a7fe0", "#2ab56e", "#b83ab5", "#e0a53a", "#3ab5b5", "#8c5ae0", "#b5a03a");

my %cssColors = (aliceblue => "#f0f8ff", antiquewhite => "#faebd7", aqua => "#00ffff",
                 aquamarine => "#7fffd4", azure => "#f0ffff", beige => "#f5f5dc",
                 bisque => "#ffe4c4", black => "#000000", blanchedalmond => "#ffebcd",
                 blue => "#0000ff", blueviolet => "#8a2be2", brown => "#a52a2a",
                 burlywood => "#deb887", cadetblue => "#5f9ea0", chartreuse => "#7fff00",
                 chocolate => "#d2691e", coral => "#ff7f50", cornflowerblue => "#6495ed",
                 cornsilk => "#fff8dc", crimson => "#dc143c", cyan => "#00ffff",
                 darkblue => "#00008b", darkcyan => "#008b8b", darkgoldenrod => "#b8860b",
                 darkgray => "#a9a9a9", darkgreen => "#006400", darkgrey => "#a9a9a9",
                 darkkhaki => "#bdb76b", darkmagenta => "#8b008b", darkolivegreen => "#556b2f",
                 darkorange => "#ff8c00", darkorchid => "#9932cc", darkred => "#8b0000",
                 darksalmon => "#e9967a", darkseagreen => "#8fbc8f", darkslateblue => "#483d8b",
                 darkslategray => "#2f4f4f", darkslategrey => "#2f4f4f", darkturquoise => "#00ced1",
                 darkviolet => "#9400d3", deeppink => "#ff1493", deepskyblue => "#00bfff",
                 dimgray => "#696969", dimgrey => "#696969", dodgerblue => "#1e90ff",
                 firebrick => "#b22222", floralwhite => "#fffaf0", forestgreen => "#228b22",
                 fuchsia => "#ff00ff", gainsboro => "#dcdcdc", ghostwhite => "#f8f8ff",
                 gold => "#ffd700", goldenrod => "#daa520", gray => "#808080",
                 green => "#008000", greenyellow => "#adff2f", grey => "#808080",
                 honeydew => "#f0fff0", hotpink => "#ff69b4", indianred => "#cd5c5c",
                 indigo => "#4b0082", ivory => "#fffff0", khaki => "#f0e68c",
                 lavender => "#e6e6fa", lavenderblush => "#fff0f5", lawngreen => "#7cfc00",
                 lemonchiffon => "#fffacd", lightblue => "#add8e6", lightcoral => "#f08080",
                 lightcyan => "#e0ffff", lightgoldenrodyellow => "#fafad2", lightgray => "#d3d3d3",
                 lightgreen => "#90ee90", lightgrey => "#d3d3d3", lightpink => "#ffb6c1",
                 lightsalmon => "#ffa07a", lightseagreen => "#20b2aa", lightskyblue => "#87cefa",
                 lightslategray => "#778899", lightslategrey => "#778899", lightsteelblue => "#b0c4de",
                 lightyellow => "#ffffe0", lime => "#00ff00", limegreen => "#32cd32",
                 linen => "#faf0e6", magenta => "#ff00ff", maroon => "#800000",
                 mediumaquamarine => "#66cdaa", mediumblue => "#0000cd", mediumorchid => "#ba55d3",
                 mediumpurple => "#9370db", mediumseagreen => "#3cb371", mediumslateblue => "#7b68ee",
                 mediumspringgreen => "#00fa9a", mediumturquoise => "#48d1cc", mediumvioletred => "#c71585",
                 midnightblue => "#191970", mintcream => "#f5fffa", mistyrose => "#ffe4e1",
                 moccasin => "#ffe4b5", navajowhite => "#ffdead", navy => "#000080",
                 oldlace => "#fdf5e6", olive => "#808000", olivedrab => "#6b8e23",
                 orange => "#ffa500", orangered => "#ff4500", orchid => "#da70d6",
                 palegoldenrod => "#eee8aa", palegreen => "#98fb98", paleturquoise => "#afeeee",
                 palevioletred => "#db7093", papayawhip => "#ffefd5", peachpuff => "#ffdab9",
                 peru => "#cd853f", pink => "#ffc0cb", plum => "#dda0dd",
                 powderblue => "#b0e0e6", purple => "#800080", rebeccapurple => "#663399",
                 red => "#ff0000", rosybrown => "#bc8f8f", royalblue => "#4169e1",
                 saddlebrown => "#8b4513", salmon => "#fa8072", sandybrown => "#f4a460",
                 seagreen => "#2e8b57", seashell => "#fff5ee", sienna => "#a0522d",
                 silver => "#c0c0c0", skyblue => "#87ceeb", slateblue => "#6a5acd",
                 slategray => "#708090", slategrey => "#708090", snow => "#fffafa",
                 springgreen => "#00ff7f", steelblue => "#4682b4", tan => "#d2b48c",
                 teal => "#008080", thistle => "#d8bfd8", tomato => "#ff6347",
                 turquoise => "#40e0d0", violet => "#ee82ee", wheat => "#f5deb3",
                 white => "#ffffff", whitesmoke => "#f5f5f5", yellow => "#ffff00",
                 yellowgreen => "#9acd32");

sub new {

    my $class = shift;
    my %parameters = @_;

    my $self = $class->SUPER::new(%parameters);
    $self->_init({ sequence     => undef,
                   structure    => undef,
                   file         => undef,
                   values       => [],
                   layout       => "auto",
                   tolerance    => 0,
                   maxAutoLen   => 1000,
                   colorScale   => "gradient",
                   legend       => {},
                   missingColor => "#8f8f8f",
                   plotIndices  => 0,
                   indicesStep  => 10,
                   plotLegend   => 0,
                   legendTitle  => undef,
                   legendScale  => 1,
                   baseRadius   => 12,
                   plotBases    => 1,
                   plotCircles  => 1,
                   plotPairs    => 1,
                   padding      => 40,
                   scale        => 1,
                   overwrite    => 0,
                   _coords      => [],
                   _pairs       => [],
                   _pkpairs     => [],
                   _pairArray   => [],
                   _stretched   => {},
                   _legendKeys  => [],
                   _layout      => undef }, \%parameters);

    $self->_validate();

    return($self);

}

sub _validate {

    my $self = shift;

    $self->{layout} = lc($self->{layout});
    $self->{colorScale} = lc($self->{colorScale});

    $self->throw("No structure provided") if (!defined $self->{structure});
    $self->throw("No output file provided") if (!defined $self->{file});
    $self->throw("Sequence contains invalid characters") if (defined $self->{sequence} && !isna($self->{sequence}, "-"));
    $self->throw("Structure is not balanced") if (!isdbbalanced($self->{structure}));
    $self->throw("Structure is not a valid dot-bracket") if (!isdotbracket($self->{structure}));
    $self->throw("Sequence and structure have different lengths") if (defined $self->{sequence} && length($self->{sequence}) != length($self->{structure}));
    $self->throw("Layout must be \"auto\", \"naview\", \"radiate\" or \"extradiate\"") if ($self->{layout} !~ /^(?:auto|naview|radiate|extradiate)$/);
    $self->throw("Color scale must be \"gradient\" or \"discrete\"") if ($self->{colorScale} !~ /^(?:gradient|discrete)$/);
    $self->throw("Tolerance must be a positive integer") if (!ispositive($self->{tolerance}) || !isint($self->{tolerance}));
    $self->throw("maxAutoLen must be a positive integer") if (!ispositive($self->{maxAutoLen}) || !isint($self->{maxAutoLen}));
    $self->throw("Values must be provided as an ARRAY reference") if (ref($self->{values}) ne "ARRAY");
    $self->throw("Values array is longer than the RNA") if (@{$self->{values}} > length($self->{structure}));
    $self->throw("Legend must be provided as an HASH reference") if (ref($self->{legend}) ne "HASH");
    $self->throw("legendScale must be a positive number") if (!ispositive($self->{legendScale}) || !$self->{legendScale});
    $self->throw("Base radius must be a positive number") if (!ispositive($self->{baseRadius}));
    $self->throw("Scale must be a positive number") if (!ispositive($self->{scale}) || !$self->{scale});
    for (qw(plotLegend plotIndices plotBases plotCircles plotPairs)) { $self->throw("$_ must be BOOL") if (!isbool($self->{$_})); }

    my $missing = _normalizeColor($self->{missingColor});

    $self->throw("missingColor is not a valid CSS color (\"" . $self->{missingColor} . "\")") if (!defined $missing);

    $self->{missingColor} = $missing;

    foreach my $key (keys %{$self->{legend}}) {

        my $color = _normalizeColor($self->{legend}->{$key});

        $self->throw("Legend color for key \"$key\" is not a valid CSS color (\"" . $self->{legend}->{$key} . "\")") if (!defined $color);

        $self->{legend}->{$key} = $color;

        $self->throw("Legend keys must be numeric when colorScale is \"gradient\" (key: \"$key\")") if ($self->{colorScale} eq "gradient" && !isnumeric($key));

    }

    if ($self->{colorScale} eq "gradient") {

        foreach my $value (@{$self->{values}}) {

            $self->throw("Values must be numeric when colorScale is \"gradient\"") if (defined $value && !isnumeric($value) && !isnan($value));

        }

        $self->{_legendKeys} = [sort { $a <=> $b } keys %{$self->{legend}}];

    }
    else { $self->{_legendKeys} = [_sortKeys(keys %{$self->{legend}})]; }

    $self->{sequence} = uc(dna2rna($self->{sequence})) if (defined $self->{sequence});

}

sub _normalizeColor {

    my $color = shift;

    return if (!defined $color);

    $color =~ s/^\s+|\s+$//g;

    return(lc($color)) if ($color =~ m/^#[0-9a-fA-F]{6}$/);

    if ($color =~ m/^#([0-9a-fA-F])([0-9a-fA-F])([0-9a-fA-F])$/) { return(lc("#" . $1 . $1 . $2 . $2 . $3 . $3)); }
    elsif ($color =~ m/^rgba?\(([^)]+)\)$/i) {

        my @c = split(/\s*[,\s\/]\s*/, $1);

        return if (@c < 3);

        for (0 .. 2) {

            $c[$_] =~ s/^\s+|\s+$//g;
            $c[$_] = $c[$_] =~ m/%$/ ? 255 * ($c[$_] =~ s/%$//r) / 100 : $c[$_];

            return if (!isnumeric($c[$_]));

            $c[$_] = 0 if ($c[$_] < 0);
            $c[$_] = 255 if ($c[$_] > 255);

        }

        return(sprintf("#%02x%02x%02x", map { int($_ + 0.5) } @c[0 .. 2]));

    }

    return($cssColors{lc($color)}) if (exists $cssColors{lc($color)});

    return;

}

sub _valueToColor {

    my ($self, $v) = @_;

    my @keys = @{$self->{_legendKeys}};

    return($self->{missingColor}) if (!@keys || !defined $v);

    if ($self->{colorScale} eq "discrete") { return(exists $self->{legend}->{$v} ? $self->{legend}->{$v} : $self->{missingColor}); }

    return($self->{missingColor}) if (!isnumeric($v));
    return($self->{legend}->{$keys[0]}) if (@keys == 1 || $v <= $keys[0]);
    return($self->{legend}->{$keys[-1]}) if ($v >= $keys[-1]);

    for my $i (0 .. $#keys - 1) {

        if ($v >= $keys[$i] && $v <= $keys[$i + 1]) {

            my $t = ($keys[$i + 1] - $keys[$i]) ? ($v - $keys[$i]) / ($keys[$i + 1] - $keys[$i]) : 0;

            return(_lerpColor($self->{legend}->{$keys[$i]}, $self->{legend}->{$keys[$i + 1]}, $t));

        }

    }

    return($self->{legend}->{$keys[-1]});

}

sub _sortKeys {

    my @keys = @_;

    return(sort { $a <=> $b } @keys) if (!grep { !isnumeric($_) } @keys);

    return(sort { $a cmp $b } @keys);

}

sub _hex2rgb { my $h = shift; return(map { hex(substr($h, $_ * 2 + 1, 2)) / 255 } (0 .. 2)); }

sub _lerpColor {

    my ($a, $b, $t) = @_;

    my @ca = _hex2rgb($a);
    my @cb = _hex2rgb($b);

    return("#" . join("", map { sprintf("%02x", int(_clamp01($ca[$_] + ($cb[$_] - $ca[$_]) * $t) * 255 + 0.5)) } (0 .. 2)));

}

sub _clamp01 { my $x = shift; return($x < 0 ? 0 : ($x > 1 ? 1 : $x)); }

sub _contrastTextColor {

    my $hex = shift;

    return("#1a1a2e") if (!defined $hex || $hex !~ m/^#[0-9a-fA-F]{6}$/);

    my @rgb = _hex2rgb($hex);
    my @lin = map { $_ <= 0.03928 ? $_ / 12.92 : (($_ + 0.055) / 1.055) ** 2.4 } @rgb;
    my $L = 0.2126 * $lin[0] + 0.7152 * $lin[1] + 0.0722 * $lin[2];

    return($L > CONTRAST_LIMIT ? "#1a1a2e" : "#f0f6ff");

}

#
# Counts the backbone segments that cross. Segments listed in the $ignore hashref
# (stretched segments, drawn interrupted where other structure passes) do not count
#
sub _scoreOverlaps {

    my ($self, $coords, $ignore) = @_;

    my $n = @{$coords};
    my $count = 0;

    for (my $i = 0; $i < $n - 1; $i++) {

        next if (defined $ignore && exists $ignore->{$i});

        my ($x1, $y1) = ($coords->[$i]->{x}, $coords->[$i]->{y});
        my ($x2, $y2) = ($coords->[$i + 1]->{x}, $coords->[$i + 1]->{y});
        my ($lox, $hix) = $x1 < $x2 ? ($x1, $x2) : ($x2, $x1);
        my ($loy, $hiy) = $y1 < $y2 ? ($y1, $y2) : ($y2, $y1);

        for (my $j = $i + 2; $j < $n - 1; $j++) {

            next if (defined $ignore && exists $ignore->{$j});

            my ($x3, $y3) = ($coords->[$j]->{x}, $coords->[$j]->{y});
            my ($x4, $y4) = ($coords->[$j + 1]->{x}, $coords->[$j + 1]->{y});

            next if (($x3 < $lox && $x4 < $lox) || ($x3 > $hix && $x4 > $hix) ||
                     ($y3 < $loy && $y4 < $loy) || ($y3 > $hiy && $y4 > $hiy));

            my $d1 = _cross($x3, $y3, $x4, $y4, $x1, $y1);
            my $d2 = _cross($x3, $y3, $x4, $y4, $x2, $y2);
            my $d3 = _cross($x1, $y1, $x2, $y2, $x3, $y3);
            my $d4 = _cross($x1, $y1, $x2, $y2, $x4, $y4);

            $count++ if ((($d1 > 0 && $d2 < 0) || ($d1 < 0 && $d2 > 0)) &&
                         (($d3 > 0 && $d4 < 0) || ($d3 < 0 && $d4 > 0)));

        }

    }

    return($count);

}

#
# Cross product of the vectors from ($ox, $oy) to ($ax, $ay) and to ($bx, $by)
#
sub _cross {

    my ($ox, $oy, $ax, $ay, $bx, $by) = @_;

    return(($ax - $ox) * ($by - $oy) - ($ay - $oy) * ($bx - $ox));

}

sub _autoRotate {

    my ($self, $result) = @_;

    my ($best, $bestAngle) = (undef, 0);

    for my $step (0 .. 179) {

        my $a = $step * Core::Mathematics::pi / 180;
        my ($cosA, $sinA) = (cos($a), sin($a));
        my ($minX, $maxX, $minY, $maxY);

        foreach my $c (@{$result->{coords}}) {

            my $x = $c->{x} * $cosA - $c->{y} * $sinA;
            my $y = $c->{x} * $sinA + $c->{y} * $cosA;
            $minX = $x if (!defined $minX || $x < $minX);
            $maxX = $x if (!defined $maxX || $x > $maxX);
            $minY = $y if (!defined $minY || $y < $minY);
            $maxY = $y if (!defined $maxY || $y > $maxY);

        }

        my $score = ($maxX - $minX) > ($maxY - $minY) ? $maxX - $minX : $maxY - $minY;

        if (!defined $best || $score < $best) {

            $best = $score;
            $bestAngle = $a;

        }

    }

    my ($cosA, $sinA) = (cos($bestAngle), sin($bestAngle));

    foreach my $key (qw(coords centers)) {

        foreach my $c (@{$result->{$key}}) {

            my ($x, $y) = ($c->{x}, $c->{y});
            $c->{x} = $x * $cosA - $y * $sinA;
            $c->{y} = $x * $sinA + $y * $cosA;

        }

    }

    return($result);

}

sub _layout {

    my $self = shift;

    my $n = length($self->{structure});
    my @pairs = (-1) x $n;

    my @allPairs = listpairs($self->{structure});
    my (@nested, @pk);

    foreach my $pair (@allPairs) {

        if (substr($self->{structure}, $pair->[0], 1) eq "(") { push(@nested, $pair); }
        else { push(@pk, $pair); }

    }

    foreach my $pair (@nested) {

        $pairs[$pair->[0]] = $pair->[1];
        $pairs[$pair->[1]] = $pair->[0];

    }

    $self->{_pairs} = \@nested;
    $self->{_pkpairs} = \@pk;
    $self->{_pairArray} = \@pairs;

    my $result;

    if ($self->{layout} eq "radiate") {

        $result = drawRadiate(\@pairs, $n);
        $self->{_layout} = "radiate";

    }
    elsif ($self->{layout} eq "extradiate") {

        $result = drawExtRadiate(\@pairs, $n);
        $self->{_layout} = "extradiate";

    }
    elsif ($self->{layout} eq "naview") {

        $result = $self->_autoRotate(drawNAView(\@pairs, $n));
        $self->{_layout} = "naview";

    }
    else {

        if ($n > $self->{maxAutoLen}) {

            $result = $self->_autoRotate(drawNAView(\@pairs, $n));
            $self->{_layout} = "naview";

        }
        else {

            # Extended Radiate first, then Radiate, then NAView: a later layout is taken only
            # when it has fewer crossings than the best one so far, beyond the tolerance
            # (about 4 crossings per overlapping helix pair). Crossings over stretched
            # segments do not count
            my $threshold = $self->{tolerance} * 4;
            my $ext = drawExtRadiate(\@pairs, $n);
            my ($best, $bestLayout, $sBest) = ($ext, "extradiate", $self->_scoreOverlaps($ext->{coords}, $ext->{stretched}));

            if ($sBest > $threshold) {

                my $rad = drawRadiate(\@pairs, $n);
                my $sRad = $self->_scoreOverlaps($rad->{coords});

                ($best, $bestLayout, $sBest) = ($rad, "radiate", $sRad) if ($sRad + $threshold < $sBest);

                my $nav = drawNAView(\@pairs, $n);
                my $sNav = $self->_scoreOverlaps($nav->{coords});

                ($best, $bestLayout, $sBest) = ($self->_autoRotate($nav), "naview", $sNav) if ($sNav + $threshold < $sBest);

            }

            $result = $best;
            $self->{_layout} = $bestLayout;

        }

    }

    $self->{_coords} = $result->{coords};
    $self->{_stretched} = $result->{stretched} || {};

    return($result);

}

sub layout { return($_[0]->{_layout}); }

sub plot {

    my $self = shift;

    $self->_layout();

    my $n = length($self->{structure});
    my $r = $self->{baseRadius};
    my $coords = $self->{_coords};

    my ($minX, $maxX, $minY, $maxY);

    foreach my $c (@{$coords}) {

        $minX = $c->{x} if (!defined $minX || $c->{x} < $minX);
        $maxX = $c->{x} if (!defined $maxX || $c->{x} > $maxX);
        $minY = $c->{y} if (!defined $minY || $c->{y} < $minY);
        $maxY = $c->{y} if (!defined $maxY || $c->{y} > $maxY);

    }

    my $pad = $self->{padding} + $r + ($self->{plotIndices} ? 26 : 0);
    my ($legendW, $legendH) = (0, 0);

    if ($self->{plotLegend} && @{$self->{_legendKeys}}) {

        my $ls = $self->{legendScale};

        $legendW = LEGEND_MARGIN * $ls + ($self->_legendMetrics())[2];
        $legendH = $self->{colorScale} eq "gradient" ? 70 * $ls
                                                     : (@{$self->{_legendKeys}} + 1) * (LEGEND_SWATCH + LEGEND_GAP) * $ls + 30 * $ls;

    }

    # Rounded up to whole units: a fractional canvas is rounded inconsistently
    # by different tools, and the extra fraction of a unit cannot clip anything
    my $width = ceil($maxX - $minX + 2 * $pad + $legendW);
    my $contentH = $maxY - $minY + 2 * $pad;
    my $height = ceil($contentH > $legendH + 2 * $pad ? $contentH : $legendH + 2 * $pad);
    my ($offX, $offY) = ($pad - $minX, $pad - $minY);
    my $xml = Data::XML->new( heading => 0,
                              indent => 0 );

    # The viewBox keeps the drawing's own coordinate system while width and
    # height set the size it is rendered at, so scale changes the output size
    # without touching the layout
    $xml->opentag("svg", { xmlns         => "http://www.w3.org/2000/svg",
                           version       => "1.1",
                           width         => sprintf("%g", $width * $self->{scale}),
                           height        => sprintf("%g", $height * $self->{scale}),
                           viewBox       => "0 0 " . $width . " " . $height });

    my @px = map { sprintf("%.3f", $_->{x} + $offX) } @{$coords};
    my @py = map { sprintf("%.3f", $_->{y} + $offY) } @{$coords};
    my $clear = $self->{plotCircles} ? $r : ($self->{plotBases} ? $r * 0.7 : 0);

    $xml->opentag("g", { "stroke" => "#1f2328", "stroke-width" => BACKBONE_WIDTH, "stroke-linecap" => "round", fill => "none" });

    for my $i (0 .. $n - 2) {

        my $len = sqrt(($px[$i + 1] - $px[$i]) ** 2 + ($py[$i + 1] - $py[$i]) ** 2) || 1;
        my $shrink = $clear * 1.1 / $len;
        $shrink = 0.45 if ($shrink > 0.45);

        # Stretched segments are drawn thicker, as the pieces not covered by other structure
        if (exists $self->{_stretched}->{$i}) {

            foreach my $piece ($self->_stretchedPieces(\@px, \@py, $i, $r * 1.8)) {

                my ($t0, $t1) = @{$piece};
                $t0 = $shrink if ($t0 < $shrink);
                $t1 = 1 - $shrink if ($t1 > 1 - $shrink);

                next if ($t1 <= $t0);

                $xml->emptytag("line", { x1             => sprintf("%.3f", $px[$i] + ($px[$i + 1] - $px[$i]) * $t0),
                                         y1             => sprintf("%.3f", $py[$i] + ($py[$i + 1] - $py[$i]) * $t0),
                                         x2             => sprintf("%.3f", $px[$i] + ($px[$i + 1] - $px[$i]) * $t1),
                                         y2             => sprintf("%.3f", $py[$i] + ($py[$i + 1] - $py[$i]) * $t1),
                                         "stroke-width" => STRETCHED_BACKBONE_WIDTH });

            }

            next;

        }

        $xml->emptytag("line", { x1 => sprintf("%.3f", $px[$i] + ($px[$i + 1] - $px[$i]) * $shrink),
                                 y1 => sprintf("%.3f", $py[$i] + ($py[$i + 1] - $py[$i]) * $shrink),
                                 x2 => sprintf("%.3f", $px[$i + 1] - ($px[$i + 1] - $px[$i]) * $shrink),
                                 y2 => sprintf("%.3f", $py[$i + 1] - ($py[$i + 1] - $py[$i]) * $shrink) });

    }

    $xml->closelasttag();

    if ($self->{plotPairs}) {

        $xml->opentag("g", { "stroke" => "#1f2328", "stroke-width" => BOND_WIDTH, "stroke-linecap" => "round", fill => "none" });

        foreach my $pair (@{$self->{_pairs}}) {

            my ($i, $j) = @{$pair};
            my ($b1, $b2) = defined $self->{sequence} ? (substr($self->{sequence}, $i, 1), substr($self->{sequence}, $j, 1)) : ();
            my ($dx, $dy) = ($px[$j] - $px[$i], $py[$j] - $py[$i]);
            my $len = sqrt($dx * $dx + $dy * $dy) || 1;
            my $shrink = $clear * 1.3 / $len;
            my ($x1, $y1) = ($px[$i] + $dx * $shrink, $py[$i] + $dy * $shrink);
            my ($x2, $y2) = ($px[$j] - $dx * $shrink, $py[$j] - $dy * $shrink);
            my ($mx, $my) = (($px[$i] + $px[$j]) / 2, ($py[$i] + $py[$j]) / 2);

            if (defined $self->{sequence}) {

                my $isGC = (($b1 eq "G" && $b2 eq "C") || ($b1 eq "C" && $b2 eq "G"));
                my $isGU = (($b1 eq "G" && $b2 eq "U") || ($b1 eq "U" && $b2 eq "G"));

                if (!rnapair($b1, $b2)) { $self->_bondDot($xml, $mx, $my); }
                elsif ($isGC) {

                    my ($nx, $ny) = (-$dy / $len, $dx / $len);

                    foreach my $sign (1, -1) {

                        $xml->emptytag("line", { x1 => sprintf("%.3f", $x1 + $sign * $nx * BP_OFFSET),
                                                 y1 => sprintf("%.3f", $y1 + $sign * $ny * BP_OFFSET),
                                                 x2 => sprintf("%.3f", $x2 + $sign * $nx * BP_OFFSET),
                                                 y2 => sprintf("%.3f", $y2 + $sign * $ny * BP_OFFSET) });

                    }

                }
                else {

                    $xml->emptytag("line", { x1 => sprintf("%.3f", $x1), 
                                             y1 => sprintf("%.3f", $y1),
                                             x2 => sprintf("%.3f", $x2), 
                                             y2 => sprintf("%.3f", $y2) });

                    $self->_bondDot($xml, $mx, $my) if ($isGU);

                }

            }
            else {

                $xml->emptytag("line", { x1 => sprintf("%.3f", $x1), 
                                         y1 => sprintf("%.3f", $y1),
                                         x2 => sprintf("%.3f", $x2), 
                                         y2 => sprintf("%.3f", $y2) });

            }

        }

        $xml->closelasttag();

        if (@{$self->{_pkpairs}}) {

            # Pseudoknotted pairs are drawn as dashed arcs, one color per pseudoknot (when more
            # than one), and all the arcs of a pseudoknot bend to the side most of them prefer
            my @stems = $self->_pkStems();
            my $occupancy = _pkOccupancy(\@px, \@py);

            $xml->opentag("g", { "stroke-width"     => BOND_WIDTH,
                                 "stroke-linecap"   => "round",
                                 "stroke-dasharray" => "5 3",
                                 fill               => "none" });

            for my $s (0 .. $#stems) {

                my $color = @stems > 1 ? $pkPalette[$s % @pkPalette] : PK_COLOR;
                my @arcs = map { _pkArc(\@px, \@py, @{$_}, $occupancy) } @{$stems[$s]};
                my ($votes, $diff) = (0, 0);

                foreach my $arc (@arcs) {

                    $votes += $arc->{pref};
                    $diff += $arc->{diff};

                }

                my $sign = $votes > 0 ? 1 : ($votes < 0 ? -1 : ($diff >= 0 ? 1 : -1));

                foreach my $arc (@arcs) { $xml->emptytag("path", { d => _pkArcPath($arc, $sign, $clear * 1.3), stroke => $color }); }

            }

            $xml->closelasttag();

        }

    }

    if ($self->{plotIndices}) {

        $xml->opentag("g", { "font-family" => "monospace, Courier New, Courier, Liberation Mono", 
                             "font-size"   => 12,
                             fill          => "#656d76", 
                             "text-anchor" => "middle" });

        for my $i (0 .. $n - 1) {

            next if (($i + 1) % $self->{indicesStep} && $i != 0 && $i != $n - 1);

            my ($cx, $cy) = (($minX + $maxX) / 2 + $offX, ($minY + $maxY) / 2 + $offY);
            my ($dx, $dy) = ($px[$i] - $cx, $py[$i] - $cy);
            my $d = sqrt($dx * $dx + $dy * $dy) || 1;

            $xml->tagline("text", $i + 1, { x  => sprintf("%.3f", $px[$i] + $dx / $d * 24),
                                            y  => sprintf("%.3f", $py[$i] + $dy / $d * 24),
                                            dy => "0.35em" });

        }

        $xml->closelasttag();

    }

    if ($self->{plotBases} || $self->{plotCircles}) {

        $xml->opentag("g");

        for my $i (0 .. $n - 1) {

            my $fill = $self->_valueToColor($self->{values}->[$i]);

            $xml->emptytag("circle", { cx             => $px[$i], 
                                       cy             => $py[$i], 
                                       r              => $r,
                                       fill           => $fill, 
                                       stroke         => "#1f2328",
                                       "stroke-width" => BASE_STROKE_WIDTH }) if ($self->{plotCircles});

            next if (!$self->{plotBases});

            my $textColor = $self->{plotCircles} ? _contrastTextColor($fill) : $fill;
            my $fontSize = $r * BASE_FONT_SIZE;

            $xml->tagline("text", defined $self->{sequence} ? substr($self->{sequence}, $i, 1) : "",
                          { x             => $px[$i], 
                            y             => $py[$i],
                            dy            => sprintf("%.3f", $fontSize * BASE_FONT_BASELINE),
                            "text-anchor" => "middle",
                            "font-family" => "monospace, Courier New, Courier, Liberation Mono",
                            "font-weight" => "bold", 
                            "font-size"   => sprintf("%.2f", $fontSize),
                             fill         => $textColor });

        }

        $xml->closelasttag();

    }

    $self->_legend($xml, $width - $legendW + LEGEND_MARGIN * $self->{legendScale}, $pad) if ($self->{plotLegend} && @{$self->{_legendKeys}});

    $xml->closealltags();

    my $io = Data::IO::XML->new(file      => $self->{file},
                                mode      => "w",
                                overwrite => $self->{overwrite});
    $io->write($xml);
    $io->close();

    return(1);

}

#
# Pieces of the stretched segment $i (joining bases $i and $i + 1) left free by the rest
# of the structure, as [t0, t1] fractions of the segment. The segment is interrupted
# where bases come within $clearance of it or backbone crosses it. Gaps caused by the
# same exterior domain, or by domains nested in one another, are merged, so the line
# runs behind the structure in one go, and short slivers between two such gaps are
# dropped
#
sub _stretchedPieces {

    my ($self, $px, $py, $i, $clearance) = @_;

    my $pairs = $self->{_pairArray};
    my $n = @{$px};
    my ($dx, $dy) = ($px->[$i + 1] - $px->[$i], $py->[$i + 1] - $py->[$i]);
    my $len = sqrt($dx * $dx + $dy * $dy);

    return() if ($len < 1e-9);

    my ($ux, $uy) = ($dx / $len, $dy / $len);
    my @gaps;

    for my $k (0 .. $n - 1) {

        next if ($k == $i || $k == $i + 1);

        my ($qx, $qy) = ($px->[$k] - $px->[$i], $py->[$k] - $py->[$i]);
        my $t = $qx * $ux + $qy * $uy;

        next if ($t <= 0 || $t >= $len);

        push(@gaps, _stretchGap($t, $clearance, $len, _outerRegion($pairs, $k))) if (abs($qx * $uy - $qy * $ux) < $clearance);

    }

    for my $s (0 .. $n - 2) {

        next if (abs($s - $i) <= 1);

        my ($rx, $ry) = ($px->[$s + 1] - $px->[$s], $py->[$s + 1] - $py->[$s]);
        my $den = $dx * $ry - $dy * $rx;

        next if (abs($den) < 1e-9);

        my $t = (($px->[$s] - $px->[$i]) * $ry - ($py->[$s] - $py->[$i]) * $rx) / $den;
        my $u = (($px->[$s] - $px->[$i]) * $dy - ($py->[$s] - $py->[$i]) * $dx) / $den;

        push(@gaps, _stretchGap($t * $len, $clearance * 0.6, $len, _outerRegion($pairs, $s))) if ($t > 0 && $t < 1 && $u > 0 && $u < 1);

    }

    return([0, 1]) if (!@gaps);

    my @merged;

    foreach my $gap (sort { $a->{t0} <=> $b->{t0} } @gaps) {

        my $prev = $merged[-1];

        if (defined $prev && ($gap->{t0} <= $prev->{t1} || _regionsNested($prev->{r}, $gap->{r}))) {

            $prev->{t1} = $gap->{t1} if ($gap->{t1} > $prev->{t1});
            $prev->{r} = $gap->{r} if ($gap->{r}->[1] - $gap->{r}->[0] > $prev->{r}->[1] - $prev->{r}->[0]);

        }
        else { push(@merged, { %{$gap} }); }

    }

    my ($pos, @pieces) = (0);

    foreach my $gap (@merged) {

        push(@pieces, [$pos, $gap->{t0}]) if ($gap->{t0} > $pos);
        $pos = $gap->{t1} if ($gap->{t1} > $pos);

    }

    push(@pieces, [$pos, 1]) if ($pos < 1);

    # Only the ends leading into the free line are kept at any length
    return(grep { ($_->[1] - $_->[0]) * $len > 1 &&
                  ($_->[0] == 0 || $_->[1] == 1 || ($_->[1] - $_->[0]) * $len >= Graphics::RNA::Utils::BASE_PAIR_DISTANCE) } @pieces);

}

#
# Gap of half width $half around position $t along a stretched segment of length $len,
# as fractions of the segment, caused by the domain spanning $region
#
sub _stretchGap {

    my ($t, $half, $len, $region) = @_;

    my $t0 = ($t - $half) / $len;
    my $t1 = ($t + $half) / $len;

    return({ t0 => $t0 < 0 ? 0 : $t0,
             t1 => $t1 > 1 ? 1 : $t1,
             r  => $region });

}

#
# Region [m, pm] of base $k: the outermost pair enclosing $k (the whole domain standing
# on the exterior loop), or $k itself for an unpaired exterior base
#
sub _outerRegion {

    my ($pairs, $k) = @_;

    my ($m, $pm) = (-1, -1);
    ($m, $pm) = $pairs->[$k] < $k ? ($pairs->[$k], $k) : ($k, $pairs->[$k]) if ($pairs->[$k] >= 0);

    for (my $q = ($m < 0 ? $k - 1 : $m - 1); $q >= 0; $q--) {

        ($m, $pm) = ($q, $pairs->[$q]) if ($pairs->[$q] > ($pm < 0 ? $k : $pm));

    }

    return($m < 0 ? [$k, $k] : [$m, $pm]);

}

#
# True when one of two regions contains the other
#
sub _regionsNested {

    my ($r1, $r2) = @_;

    return(($r1->[0] <= $r2->[0] && $r2->[1] <= $r1->[1]) || ($r2->[0] <= $r1->[0] && $r1->[1] <= $r2->[1]));

}

#
# Pseudoknotted pairs grouped into pseudoknots: stems of consecutive pairs, which also
# continue across a bulge of up to PK_MAX_BULGE bases on one side when those bases are
# unpaired. Returns a list of stems, each an arrayref of [i, j] pairs
#
sub _pkStems {

    my $self = shift;

    my $pairs = $self->{_pairArray};
    my (@stems, %pkEnds);

    foreach my $pair (@{$self->{_pkpairs}}) { $pkEnds{$_} = 1 for (@{$pair}); }

    foreach my $pair (sort { $a->[0] <=> $b->[0] } @{$self->{_pkpairs}}) {

        my ($i, $j) = @{$pair};
        my $last = @stems ? $stems[-1]->[-1] : undef;

        if (defined $last) {

            my ($gap5, $gap3) = ($i - $last->[0] - 1, $last->[1] - $j - 1);

            if ($gap5 >= 0 && $gap3 >= 0 && ($gap5 == 0 || $gap3 == 0) &&
                ($gap5 > $gap3 ? $gap5 : $gap3) <= PK_MAX_BULGE &&
                ($gap5 > 0 ? _pkFree($pairs, \%pkEnds, $last->[0] + 1, $i - 1) : _pkFree($pairs, \%pkEnds, $j + 1, $last->[1] - 1))) {

                push(@{$stems[-1]}, [$i, $j]);

                next;

            }

        }

        push(@stems, [[$i, $j]]);

    }

    return(@stems);

}

#
# True when bases $from to $to pair with nothing, nested or pseudoknotted
#
sub _pkFree {

    my ($pairs, $pkEnds, $from, $to) = @_;

    for my $k ($from .. $to) { return(0) if ($pairs->[$k] >= 0 || $pkEnds->{$k}); }

    return(1);

}

#
# Coarse grid of the cells covered by bases (each base also marks its neighbouring cells),
# used to bend pseudoknot arcs towards the emptier side
#
sub _pkOccupancy {

    my ($px, $py) = @_;

    my ($minX, $maxX, $minY, $maxY);

    for my $k (0 .. $#{$px}) {

        $minX = $px->[$k] if (!defined $minX || $px->[$k] < $minX);
        $maxX = $px->[$k] if (!defined $maxX || $px->[$k] > $maxX);
        $minY = $py->[$k] if (!defined $minY || $py->[$k] < $minY);
        $maxY = $py->[$k] if (!defined $maxY || $py->[$k] > $maxY);

    }

    # Square cells, sized on the larger side, so that the grid has no bias in either direction
    my $span = $maxX - $minX > $maxY - $minY ? $maxX - $minX : $maxY - $minY;
    $span = 1 if ($span < 1);

    my $occupancy = { minX => $minX, maxX => $maxX, minY => $minY, maxY => $maxY,
                      cell => $span / PK_GRID, cells => {} };

    for my $k (0 .. $#{$px}) {

        my ($gx, $gy) = _pkCell($occupancy, $px->[$k], $py->[$k]);

        for my $dy (-1 .. 1) {

            for my $dx (-1 .. 1) {

                next if ($gx + $dx < 0 || $gx + $dx > PK_GRID || $gy + $dy < 0 || $gy + $dy > PK_GRID);

                $occupancy->{cells}->{($gx + $dx) . "," . ($gy + $dy)} = 1;

            }

        }

    }

    return($occupancy);

}

sub _pkCell {

    my ($occupancy, $x, $y) = @_;

    my $gx = int(($x - $occupancy->{minX}) / $occupancy->{cell});
    my $gy = int(($y - $occupancy->{minY}) / $occupancy->{cell});
    $gx = PK_GRID if ($gx > PK_GRID);
    $gy = PK_GRID if ($gy > PK_GRID);
    $gx = 0 if ($gx < 0);
    $gy = 0 if ($gy < 0);

    return($gx, $gy);

}

#
# Number of occupied cells along the quadratic curve from ($ax, $ay) to ($bx, $by) with
# control point ($cx, $cy), sampled at 7 points
#
sub _pkArcOccupancy {

    my ($occupancy, $ax, $ay, $cx, $cy, $bx, $by) = @_;

    my $sum = 0;

    for my $s (1 .. 7) {

        my $t = $s / 8;
        my $x = (1 - $t) ** 2 * $ax + 2 * (1 - $t) * $t * $cx + $t ** 2 * $bx;
        my $y = (1 - $t) ** 2 * $ay + 2 * (1 - $t) * $t * $cy + $t ** 2 * $by;

        next if ($x < $occupancy->{minX} || $x > $occupancy->{maxX} || $y < $occupancy->{minY} || $y > $occupancy->{maxY});

        my ($gx, $gy) = _pkCell($occupancy, $x, $y);
        $sum++ if ($occupancy->{cells}->{$gx . "," . $gy});

    }

    return($sum);

}

#
# Geometry of the arc of pair ($i, $j), drawn from the 5' to the 3' base so that the pairs
# of one stem, which run side by side, share the meaning of the bend sign. pref is the side
# (1 or minus 1) this arc alone would bend to, and diff how much emptier that side is
#
sub _pkArc {

    my ($px, $py, $i, $j, $occupancy) = @_;

    ($i, $j) = ($j, $i) if ($i > $j);

    my ($ax, $ay, $bx, $by) = ($px->[$i], $py->[$i], $px->[$j], $py->[$j]);
    my ($mx, $my) = (($ax + $bx) / 2, ($ay + $by) / 2);
    my $len = sqrt(($bx - $ax) ** 2 + ($by - $ay) ** 2) || 1;
    my ($nx, $ny) = (-($by - $ay) / $len, ($bx - $ax) / $len);
    my $off = $len * PK_ARC_BEND;
    my $occ1 = _pkArcOccupancy($occupancy, $ax, $ay, $mx + $nx * $off, $my + $ny * $off, $bx, $by);
    my $occ2 = _pkArcOccupancy($occupancy, $ax, $ay, $mx - $nx * $off, $my - $ny * $off, $bx, $by);

    return({ ax => $ax, ay => $ay, bx => $bx, by => $by, mx => $mx, my => $my, nx => $nx, ny => $ny, off => $off,
             pref => $occ1 <= $occ2 ? 1 : -1, diff => $occ2 - $occ1 });

}

#
# SVG path of an arc bent to side $sign, with both ends cut back by $clear so that the arc
# stops at the edge of the bases
#
sub _pkArcPath {

    my ($arc, $sign, $clear) = @_;

    my ($ax, $ay, $bx, $by) = @{$arc}{qw(ax ay bx by)};
    my ($cx, $cy) = ($arc->{mx} + $sign * $arc->{nx} * $arc->{off}, $arc->{my} + $sign * $arc->{ny} * $arc->{off});
    my @curve = ($ax, $ay, $cx, $cy, $bx, $by);
    my ($t0, $t1) = (0, 1);

    if ($clear > 0) {

        # First and last sampled positions at least $clear away from the two bases
        for (my $t = 0; $t <= 0.5; $t += 0.005) {

            my ($x, $y) = _quadPoint(@curve, $t);
            $t0 = $t;

            last if (sqrt(($x - $ax) ** 2 + ($y - $ay) ** 2) >= $clear);

        }

        for (my $t = 1; $t >= 0.5; $t -= 0.005) {

            my ($x, $y) = _quadPoint(@curve, $t);
            $t1 = $t;

            last if (sqrt(($x - $bx) ** 2 + ($y - $by) ** 2) >= $clear);

        }

    }

    # Control point of the part of the curve between $t0 and $t1
    my ($sx, $sy) = _quadPoint(@curve, $t0);
    my ($ex, $ey) = _quadPoint(@curve, $t1);
    my $qx = $ax * (1 - $t0) * (1 - $t1) + $cx * ((1 - $t0) * $t1 + $t0 * (1 - $t1)) + $bx * $t0 * $t1;
    my $qy = $ay * (1 - $t0) * (1 - $t1) + $cy * ((1 - $t0) * $t1 + $t0 * (1 - $t1)) + $by * $t0 * $t1;

    return(sprintf("M%.3f %.3f Q%.3f %.3f %.3f %.3f", $sx, $sy, $qx, $qy, $ex, $ey));

}

#
# Point at $t along the quadratic curve from ($ax, $ay) to ($bx, $by) with control point
# ($cx, $cy)
#
sub _quadPoint {

    my ($ax, $ay, $cx, $cy, $bx, $by, $t) = @_;

    return((1 - $t) ** 2 * $ax + 2 * (1 - $t) * $t * $cx + $t ** 2 * $bx,
           (1 - $t) ** 2 * $ay + 2 * (1 - $t) * $t * $cy + $t ** 2 * $by);

}

sub _bondDot {

    my ($self, $xml, $x, $y) = @_;

    $xml->emptytag("circle", { cx     => sprintf("%.3f", $x), 
                               cy     => sprintf("%.3f", $y),
                               r      => BOND_DOT_RADIUS, 
                               fill   => "#1f2328", 
                               stroke => "none" });

}

sub _hasMissing {

    my $self = shift;

    for my $i (0 .. length($self->{structure}) - 1) {

        my $v = $self->{values}->[$i];

        return(1) if (!defined $v ||
                      ($self->{colorScale} eq "discrete" && !exists $self->{legend}->{$v}) ||
                      ($self->{colorScale} eq "gradient" && !isnumeric($v)));

    }

    return(0);

}

sub _legendMetrics {

    my $self = shift;

    my $ls = $self->{legendScale};
    my $longest = 0;

    foreach my $key (@{$self->{_legendKeys}}, ($self->_hasMissing() ? "No data" : ())) { $longest = length($key) if (length($key) > $longest); }

    my $bodyW = $self->{colorScale} eq "gradient" ? LEGEND_BAR_WIDTH * $ls
                                                  : LEGEND_SWATCH * $ls + LEGEND_PAD * $ls + $longest * LEGEND_LABEL_SIZE * $ls * LEGEND_CHAR_WIDTH;
    my $titleW = defined $self->{legendTitle} ? length($self->{legendTitle}) * LEGEND_TITLE_SIZE * $ls * LEGEND_TITLE_CHAR_WIDTH : 0;

    return($bodyW, $titleW, $bodyW > $titleW ? $bodyW : $titleW);

}

sub _legend {

    my ($self, $xml, $x, $y) = @_;

    my @keys = @{$self->{_legendKeys}};
    my $ls = $self->{legendScale};
    my ($w, $h) = (LEGEND_BAR_WIDTH * $ls, LEGEND_SWATCH * $ls);
    my ($titleSize, $labelSize) = (LEGEND_TITLE_SIZE * $ls, LEGEND_LABEL_SIZE * $ls);
    my ($gap, $pad) = (LEGEND_GAP * $ls, LEGEND_PAD * $ls);
    my ($bodyW, $titleW, $blockW) = $self->_legendMetrics();
    my $cx = $x + $blockW / 2;

    $x += ($blockW - $bodyW) / 2;

    $xml->opentag("g");
    $xml->tagline("text", $self->{legendTitle},
                  { x             => sprintf("%.3f", $cx), 
                    y             => sprintf("%.3f", $y - 8 * $ls),
                    "text-anchor" => "middle", 
                    "font-family" => "Helvetica, Arial, sans-serif",
                    "font-size"   => sprintf("%.2f", $titleSize), 
                    "font-weight" => "bold", 
                    fill          => "#1f2328" })
        if (defined $self->{legendTitle});

    if ($self->{colorScale} eq "gradient") {

        my $steps = 60;
        my ($lo, $hi) = ($keys[0], $keys[-1]);

        for my $s (0 .. $steps - 1) {

            my $v = @keys > 1 ? $lo + ($hi - $lo) * $s / ($steps - 1) : $lo;

            $xml->emptytag("rect", { x      => sprintf("%.3f", $x + $w * $s / $steps),
                                     y      => $y, 
                                     width  => sprintf("%.3f", $w / $steps + 0.5),
                                     height => $h, 
                                     fill   => $self->_valueToColor($v), 
                                     stroke => "none" });

        }

        $xml->emptytag("rect", { x      => $x, 
                                 y      => $y, width => sprintf("%.3f", $w), 
                                 height => sprintf("%.3f", $h),
                                 fill   => "none", 
                                 stroke => "#1f2328", "stroke-width" => $ls });

        foreach my $label ([$x, $lo, "start"], [$x + $w, $hi, "end"]) {

            $xml->tagline("text", $label->[1], { x             => sprintf("%.3f", $label->[0]),
                                                 y             => sprintf("%.3f", $y + $h + $labelSize + 2 * $ls),
                                                 "font-family" => "monospace, Courier New, Courier, Liberation Mono",
                                                 "font-size"   => sprintf("%.2f", $labelSize),
                                                 "text-anchor" => $label->[2], fill => "#656d76" });

        }

    }
    else {

        for my $i (0 .. $#keys) {

            my $yy = $y + $i * ($h + $gap);

            $xml->emptytag("rect", { x     => $x, 
                                     y     => sprintf("%.3f", $yy),
                                     width => sprintf("%.3f", $h), height => sprintf("%.3f", $h),
                                     fill  => $self->{legend}->{$keys[$i]}, stroke => "#1f2328", "stroke-width" => $ls });
            $xml->tagline("text", $keys[$i], { x             => sprintf("%.3f", $x + $h + $pad),
                                               y             => sprintf("%.3f", $yy + $h - 3 * $ls),
                                               "font-family" => "monospace, Courier New, Courier, Liberation Mono",
                                               "font-size"   => sprintf("%.2f", $labelSize), fill => "#656d76" });

        }

    }

    if ($self->_hasMissing()) {

        my $yy = $y + ($self->{colorScale} eq "gradient" ? $h + 22 * $ls : @keys * ($h + $gap) + $gap);

        $xml->emptytag("rect", { x     => $x, 
                                 y     => sprintf("%.3f", $yy),
                                 width => sprintf("%.3f", $h), height => sprintf("%.3f", $h),
                                 fill  => $self->{missingColor}, stroke => "#1f2328", "stroke-width" => $ls });
        $xml->tagline("text", "No data", { x             => sprintf("%.3f", $x + $h + $pad),
                                           y             => sprintf("%.3f", $yy + $h - 3 * $ls),
                                           "font-family" => "monospace, Courier New, Courier, Liberation Mono",
                                           "font-size"   => sprintf("%.2f", $labelSize), fill => "#656d76" });

    }

    $xml->closelasttag();

}

1;