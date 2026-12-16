class_name HeroIdentity
extends RefCounted

# The hero's name, form names, pop words and colour palette in one place.
# These are placeholders: change them here and the HUD, pop words, controls
# text, cable colours and the hero model tint follow.
#
# Tether is a rooftop courier with wrist-mounted cable launchers. The rope the
# game calls a "line" or "cable" in every user-visible string is theirs.

const HERO_NAME := "Tether"
const GAME_TITLE := "Tether"
const HERO_TAGLINE := "Rooftop courier with wrist-mounted cable launchers"

# Two forms.
#   Flow:  fast and precise, binds downed thugs with cable, regenerates.
#   Surge: heavy and wide, cable whips, charged leap, ground pound, armour
#          against light hits, no passive regen; siphons health from a downed,
#          bound or held thug.
const FORM_FLOW := "Flow"
const FORM_SURGE := "Surge"
const POP_FLOW := "FLOW!"
const POP_SURGE := "SURGE!"
const POP_BOUND := "BOUND!"
const POP_LINE_SHOT := "TWANG!"
const POP_SIPHON := "SIPHON!"
const POP_PERFECT_RELEASE := "PERFECT!"

# Palette: teal body, amber accents, charcoal trim.
const TEAL := Color(0.05, 0.55, 0.58)
const AMBER := Color(1.0, 0.70, 0.16)
const CHARCOAL := Color(0.12, 0.13, 0.15)
# Surge: bright electric gold with a cyan rim.
const GOLD := Color(1.0, 0.82, 0.12)
const CYAN_RIM := Color(0.25, 0.95, 1.0)
const GOLD_WHITE := Color(1.0, 0.96, 0.72)

# Cable colour: amber in Flow, bright gold-white in Surge.
const LINE_FLOW := Color(1.0, 0.72, 0.20)
const LINE_SURGE := GOLD_WHITE
# What a bound thug is wrapped in.
const WRAP := Color(1.0, 0.70, 0.18, 0.85)

# Colours of the pop word and HUD label shown when the form changes.
const POP_COLOR_FLOW := Color(0.20, 0.90, 0.85)
const POP_COLOR_SURGE := Color(1.0, 0.85, 0.2)

# Health gauge fill.
const HEALTH_FLOW := Color(0.18, 0.85, 0.62)
const HEALTH_FLOW_LOW := Color(0.9, 0.2, 0.15)
const HEALTH_SURGE := Color(1.0, 0.82, 0.12)
const HEALTH_SURGE_LOW := Color(1.0, 0.45, 0.1)

static func form_name(surge: bool) -> String:
	return FORM_SURGE if surge else FORM_FLOW

static func pop_word(surge: bool) -> String:
	return POP_SURGE if surge else POP_FLOW

static func pop_color(surge: bool) -> Color:
	return POP_COLOR_SURGE if surge else POP_COLOR_FLOW

static func line_color(surge: bool) -> Color:
	return LINE_SURGE if surge else LINE_FLOW
