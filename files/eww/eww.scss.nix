{ palette }:
''
/*
Theming for eww bar (generated from modules/theme.nix; palette tokens
are interpolated from theme.palette; the body is hand-written SCSS).
*/

/* Catppuccin palette tokens */
$base:     ${palette.base};
$mantle:   ${palette.mantle};
$surface0: ${palette.surface0};
$surface1: ${palette.surface1};
$surface2: ${palette.surface2};
$text:     ${palette.text};
$subtext0: ${palette.subtext0};
$overlay0: ${palette.overlay0};
$red:      ${palette.red};
$peach:    ${palette.peach};
$yellow:   ${palette.yellow};
$green:    ${palette.green};
$teal:     ${palette.teal};
$sky:      ${palette.sky};
$blue:     ${palette.blue};
$mauve:    ${palette.mauve};

/* Back-compat aliases for existing call-sites */
$orange: $peach;
$purple: $mauve;

/* Semantic aliases */
$bg_color:           $base;
$fg_color:           $text;
$selection_bg_color: $surface1;
$selection_fg_color: $text;
$hover_bg_color:     $surface0;
$comment_fg_color:   $overlay0;
$other_monitor_fg_color: $subtext0;

/* Other variables */
$radius: 5px;
$sep: 5px;
$animation_duration: 0.2s;

/* Cofigure CSS transitions */
* {
	transition-property: opacity, width, height, background-color, color;
	transition-duration: $animation_duration;
	transition-timing-function: ease-out;
}

window {
	background: transparent;
	font-family: "Symbols Nerd Font", sans-serif;
}

.section {
	background-color: $bg_color;
	color: $fg_color;

	padding-left: $radius;
	padding-right: $radius;

	border-radius: $radius;
}

/* Workspaces widget. The class says where a workspace lives, not how full it
   is: `empty` means it does not exist yet, so any monitor may claim it;
   `occupied` means it sits on this bar's monitor; `elsewhere` means another
   monitor holds it. The three foregrounds are Catppuccin's own text ramp
   ($text > $subtext0 > $overlay0), so "elsewhere" never reads as "empty". */
.workspace-entry.empty {
	background-color: $bg_color;
	color: $comment_fg_color;
}
.workspace-entry.elsewhere {
	background-color: $bg_color;
	color: $other_monitor_fg_color;
}
.workspace-entry.occupied {
	background-color: $bg_color;
	color: $fg_color;
}
.workspace-entry.current {
	background-color: $selection_bg_color;
	color: $selection_fg_color;
}
.workspace-entry:hover {
	background-color: $hover_bg_color;
}

/* Center (window title) */
.section.center.empty {
	opacity: 0;
}

/* Special workspace badge, in the left island beside the numbers.

   Own classes rather than `.circular-progress`: that one is scoped under
   `.system-info` and belongs to the battery rings, and sharing it would mean a
   battery tweak silently resizing the badge. The label below does adopt the
   same font size and margin, but states them here so the two can diverge on
   purpose rather than by accident. Nothing here introduces a new token: an
   undefined variable fails the WHOLE stylesheet (see the popup block below),
   and silently, since the yuck parse check never reports it.

   The groove is `$surface0`, the same colour `scale trough` uses, so an idle
   badge reads as the same kind of thing as every other groove in the bar.
   `color` paints the lit arc AND is inherited by the glyph inside it, so the
   ring and the icon can never disagree. `$text` matches
   `.workspace-entry.current`, so badge and numbers read as one island; an
   accent would go here instead. */
.special-workspace {
	background-color: $surface0;
	color: $text;
	margin-left: $sep;
}

/* circular-progress clips its child to a circle centred on the WIDGET, but
   draws the child wherever its own allocation puts it -- at (0,0) by default,
   which leaves the glyph in the top-left corner and half outside the clip.
   The battery rings only look centred because of their own `margin: 5px`.
   This margin does the same job for a smaller widget; it is alignment, not
   spacing, so it must not be dropped to "tighten things up". */
/* The widget's size is pinned in the yuck (:width/:height 22), because
   circular-progress sizes itself from the child and a contour-less child does
   not count. That makes this rule responsible for the opposite thing: keeping
   the GLYPH inside the ring rather than letting it set the ring.

   The inner circle is 22 - 2*thickness = 17px, so the glyph is held well
   under that. At the battery rings' 80% it measured ~24px and overflowed the
   ring; 45% fits with room to clear the rim.

   The margin is alignment, not spacing. circular-progress centres its clip on
   the WIDGET but draws the child at its own allocation origin, so without it
   the glyph sits in the top-left corner with half of it outside the circle. */
.special-workspace label {
	font-size: 45%;
	margin: 4px;
}
/* Right */
.separator {
	color: $comment_fg_color;
	font-weight: bold;
	font-size: 22px;
	margin: 0px $sep 0px $sep;
}
.module {
}
.module .item {
	margin-left: 2px;
	margin-right: 2px;
}

/* Control sliders */
scale {
	// border: 1px solid $red;
	padding-right: $sep;
	padding-left: $sep;
}
scale trough {
	min-height: 5px;
	min-width: 50px;
	border-radius: 10px;

	background-color: $surface0;
	box-shadow: none;
	border: none;
}
scale trough highlight {
	background-color: $teal;
	border: 0;
	border-radius: 10px;
}
/* Hide the slider while keeping it */
scale slider {
	background: none;
	border: none;
	box-shadow: none;
}

/* Fix the width of the icons to prevent unequal and changing widths */
.controls .icon label {
	min-width: 13px;
}

/* Colors for the brightness and volume sliders and icons */
$volume-color: $orange;
$brightness-color: $yellow;

/* Compound, not descendant. The hover and click handlers sit on one eventbox
   rather than a nested pair, so `volume` and `icon` are two classes on the same
   element and `.volume .icon` would match nothing at all -- a silent loss of
   colour, since a selector that matches nothing is not an error. */
.volume.icon {
	color: $volume-color;
}
.brightness.icon {
	color: $brightness-color;
}

/* Control popups. The sliders live in their own windows rather than in the
   bar: a revealer takes part in layout, so opening one widened the right-hand
   section and shoved the centred window title sideways on every hover.

   This block MUST sit below the $volume-color / $brightness-color definitions
   above. SCSS resolves variables in source order, and grass treats an
   undefined one as a hard error that fails the WHOLE stylesheet -- which does
   not look like a CSS mistake at all: eww falls back to raw GTK defaults, so
   the entire bar turns white and unstyled.

   .popup-body is the eventbox wrapping the whole window; it carries no style of
   its own and exists only as the hover target that keeps the popup alive. It is
   NOT a margin around the visible body -- an eventbox is a GtkBin, so .popup
   gets its entire allocation and the two are the same 44x170 box. The landing
   area for the crossing is that whole box, which is already wide against a
   ~17px icon. */
.popup {
	background-color: $bg_color;
	border-radius: $radius;
	padding: $sep;
}
/* The generic rule above pins min-width for horizontal troughs; a vertical
   one needs the two swapped or it collapses to nothing. */
.popup scale trough {
	min-width: 5px;
	min-height: 120px;
}
.popup.volume highlight {
	background-color: $volume-color;
}
.popup.brightness highlight {
	background-color: $brightness-color;
}
/* Both popups open at the same spot, so each carries its control's glyph --
   otherwise the only thing telling them apart is the slider position. */
.popup label {
	margin-top: $sep;
}
.popup.volume label {
	color: $volume-color;
}
.popup.brightness label {
	color: $brightness-color;
}

/* System info circular bars */
.system-info .circular-progress {
	background-color: $surface0;
}
.system-info .circular-progress label {
	font-size: 80%;
	margin: 5px;
}

/* System info battery */
.system-info .circular-progress.battery.low {
	color: $red;
}
.system-info .circular-progress.battery.medium {
	color: $fg_color;
}
.system-info .circular-progress.battery.high {
	color: $green;
}
.system-info .circular-progress.battery label {
	color: $fg_color;
	font-size: 80%;
	margin: 6px;
}
.system-info .circular-progress.battery label.charging {
	color: $green;
}
.system-info .circular-progress.battery label.discharging {
	color: $yellow;
}
.system-info .circular-progress.battery label.not_charging {
	color: $fg_color;
}
.system-info .circular-progress.battery label.full {
	color: $green;
}
.system-info .circular-progress.battery label.unknown {
	color: $purple;
}

/* Clock stuff */
.clock .date {
	margin-right: $sep;
}
.clock .percent {
	color: $sky;
	margin-left: 5px;
}
.clock .percent .hour-percent {
	color: $blue;
	margin: 5px;
}
''
