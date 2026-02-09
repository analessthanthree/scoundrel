# First we make some ascii art of a card:

let big_card = '
+-------+
|V      |
|       |
|   S   |
|       |
|      V|
+-------+
'

let card = '
+-----+
|V    |
|  S  |
|    V|
+-----+
'

#################################################
# Begin make deck
#################################################

let suits = {
  spade: (char --unicode "2660")
  heart: (char --unicode "2665" | $"(ansi red)($in)(ansi reset)")
  diamond: (char --unicode "2666" | $"(ansi red)($in)(ansi reset)")
  club: (char --unicode "2663")
}

let ranks = [
  [rank, character, value];
  [ace, "A", 14],
  [two, "2", 2],
  [three, "3", 3],
  [four, "4", 4],
  [five, "5", 5],
  [six, "6", 6],
  [seven, "7", 7],
  [eight, "8", 8],
  [nine, "9", 9],
  [ten, "10", 10],
  [jack, "J", 11],
  [queen, "Q", 12],
  [king, "K", 13],
] 

let full_deck = $suits
| transpose suit character
| each {|s|
  $ranks | each {|r|
    [
      [card rank suit character value];
      [
        $"($r.character)($s.character)"
        $r.rank
        $s.suit
        $s.character
        $r.value
      ]
    ]
  }
}
| flatten | flatten

# Scoundrel deck drops all "red" (hearts and diamonds) face cards
mut deck = $full_deck
| where {|card| not ($card.value > 10 and $card.suit in [heart diamond])}
| shuffle

#################################################
# End make deck
#################################################

mut health = 20
mut forfeit = false

# Room is initialized with 4 cards
mut room = $deck | first 4
$deck = $deck | skip 4

mut prev_move = ""

# Heals can only be used once per room
mut healed = false

mut weapon = {
  weapon: null,
  card: null,
  power: null,
  defeated: null
}

mut $message = "Good luck and have fun, you Scoundrel!"

# Main gameplay loop!
while true {

  clear -k

  if $forfeit { break }
  if $health <= 0 { break }
  if ($deck | length) == 0 and ($room | length) == 0 { break }

  # Draw 3 cards when you've "cleared" a room
  if ($room | length) == 1 {
    # Draw 3 cards
    $room = $room | append ($deck | first 3)
    $deck = $deck | skip 3
    # New turn, so you're allowed to heal again
    $healed = false
    $message = [$message "Next room!"] | str join "\n"
  }

  # Status
  print {
    Message: $message
    Health: $health
    "Deck Size": ($deck | length)
    Room: ($room | get card | str join " ")
    Weapon: $weapon.weapon
    Defeated: $weapon.defeated
  }

  # Player select card to play, run, or forfeit
  let move = $room.card
  | if ($room | length) == 4 and not ($prev_move == "Run") {append "Run"} else {$in}
  | append "Forfeit"
  | input list

  $forfeit =  $move == "Forfeit"
  if $forfeit { continue }

  if $move == "Run" {
    if $prev_move == "Run" {
      $message = "Cannot run two turns in a row!"
      continue
    }
    # Move current floor to bottom of deck
    # Draw 4 new cards for new floor
    $prev_move = "Run"
    $deck = $deck | append $room
    $room = $deck | first 4
    $deck = $deck | skip 4
    $message = "Ran from room!"
    continue
  }

  let $card = $room
  | where $it.card == $move
  | get 0

  if $card.suit == "club" or $card.suit == "spade" {
    let hp_before = $health
    # You can always attack any monster with a "fresh" weapon
    if $weapon.weapon != null and ($weapon.power | default 100) >= $card.value {
      $"Weapon: ($weapon.weapon)"
    } else {[]}
    | append [
      "Barehanded"
      "Cancel"
    ]
    | input list $"Fight ($card.card)?"
    | if $in == "Cancel" {
      continue
    } else if $in == "Barehanded" {
      $health = $health - $card.value
    } else if $card.value >= $weapon.card.value {
      $health = $health - ($card.value - $weapon.card.value)
    }
    $weapon = $weapon
    | upsert defeated ([$weapon.defeated $card.card] | str join " ")
    | upsert power $card.value
    $message = $"Defeated monster ($card.card)! Took ($hp_before - $health) damage!"
  }

  if $card.suit == "heart" {
    ["Yes" "No"]
    | input list $"(if $healed {"Discard"} else {"Use"}) heal potion?"
    | if $in == "No" { continue }

    if not $healed {
      $health = $health + $card.value
      | append 20
      | math min
      $message = $"Healed ($card.value) health!"
      $healed = true
    }
  }

  if $card.suit == "diamond" {
    ["Yes" "No"]
    | input list $"Equip new weapon ($card.card)?"
    | if $in == "No" {
        continue
    } 
    $weapon = $weapon
    | upsert weapon $card.card
    | upsert card $card
    | upsert power 100
    | upsert defeated ""
    $message = $"Equipped new weapon: ($card.card)!"
  }

  # Drop card from hand
  $room = $room
  | where {|c| $c.card != $card.card}

  $prev_move = $card.card
}

if $forfeit or $health <= 0 {
  $message = "Better luck next time!"
}

if ($deck | length) == 0 and ($room | length) == 0 {
  $message = "You win!"
}

# Status
print {
  Message: $message
  Health: $health
  "Deck Size": ($deck | length)
  Room: ($room | get card | str join " ")
  Weapon: $weapon.weapon
  Defeated: $weapon.defeated
}
