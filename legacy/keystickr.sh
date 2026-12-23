#!/bin/bash

set -euo pipefail

# key code reference
# https://developer.apple.com/library/archive/technotes/tn2450/_index.html
KEY_ESCAPE="0x700000029"
KEY_CAPSLOCK="0x700000039"
KEY_LEFTALT="0x7000000E2"
KEY_LEFTGUI="0x7000000E3"
KEY_RIGHTALT="0x7000000E6"
KEY_RIGHTGUI="0x7000000E7"
KEY_NONUSBACKSLASHPIPE="0x700000064"
KEY_APPLICATION="0x700000065"
KEY_NONUSPOUNDTILDE="0x700000032"
KEY_QUOTES="0x700000034"
KEY_GRAVEACCENTTILDE="0x700000035"
KEY_EQUALSPLUS="0x70000002E"
KEY_OPENBRACES="0x70000002F"
KEY_DASHUNDERSCORE="0x70000002D"
KEY_SLASHQUESTIONMARK="0x700000038"

DEVICE_RK61BT="0x3412"
DEVICE_RK61="0x0065"
DEVICE_GK87="0x0907"
DEVICE_ROG="0x184d"
DEVICE_INTERNAL_2019="0x340"
DEVICE_INTERNAL_2021="0x343"

mappings=()
product_id=""
operation="set"

_add_mapping() {
  cmd='{"HIDKeyboardModifierMappingSrc":'$1',"HIDKeyboardModifierMappingDst":'$2'}'
  mappings+=("$cmd")
}

_clear_mappings() {
  mappings=()
}

_set_product() {
  product_id=$1
}

_set_operation() {
  operation=$1
}

_mapping_list() {
  cmd=''
  # the garbage in the for expression is to allow iteration over empty array, thanks bash
  # https://stackoverflow.com/questions/7577052/bash-empty-array-expansion-with-set-u
  for mapping in ${mappings[@]+"${mappings[@]}"}; do
    cmd+="$mapping,"
  done

  echo "[${cmd%?}]"
}

_property_argument() {
  if [ "$operation" = "set" ]; then
    echo '--set {"UserKeyMapping":'"$(_mapping_list)"'}'
  else
    echo '--get UserKeyMapping'
  fi
}

_matching_argument() {
  if [ -n "$product_id" ]; then
    echo '--matching {"ProductID":'"$product_id"'}'
  fi
}

clear_mappings() {
  _clear_mappings
}

swap_left_modifier_keys() {
  _add_mapping "$KEY_LEFTALT" "$KEY_LEFTGUI"
  _add_mapping "$KEY_LEFTGUI" "$KEY_LEFTALT"
}

swap_right_modifier_keys() {
  _add_mapping "$KEY_RIGHTALT" "$KEY_RIGHTGUI"
  _add_mapping "$KEY_RIGHTGUI" "$KEY_RIGHTALT"
}

swap_caps_lock_esc() {
  _add_mapping "$KEY_ESCAPE" "$KEY_CAPSLOCK"
  _add_mapping "$KEY_CAPSLOCK" "$KEY_ESCAPE"
}

make_caps_lock_esc() {
  _add_mapping "$KEY_CAPSLOCK" "$KEY_ESCAPE"
}

make_application_right_gui() {
  _add_mapping "$KEY_APPLICATION" "$KEY_RIGHTGUI"
}

swap_mode_us_windows() {
  _add_mapping "$KEY_NONUSBACKSLASHPIPE" "$KEY_GRAVEACCENTTILDE"
  _add_mapping "$KEY_GRAVEACCENTTILDE" "$KEY_NONUSBACKSLASHPIPE"
}

swap_mode_pt_windows() {
  _add_mapping "$KEY_GRAVEACCENTTILDE" "$KEY_NONUSPOUNDTILDE"
  _add_mapping "$KEY_NONUSBACKSLASHPIPE" "$KEY_GRAVEACCENTTILDE"
  _add_mapping "$KEY_EQUALSPLUS" "$KEY_NONUSBACKSLASHPIPE"
  _add_mapping "$KEY_OPENBRACES" "$KEY_EQUALSPLUS"
  _add_mapping "$KEY_QUOTES" "$KEY_OPENBRACES"
  _add_mapping "$KEY_NONUSPOUNDTILDE" "$KEY_QUOTES"
}

swap_mode_60_percent() {
  _add_mapping "$KEY_CAPSLOCK" "$KEY_ESCAPE"
  _add_mapping "$KEY_NONUSBACKSLASHPIPE" "$KEY_SLASHQUESTIONMARK"
  _add_mapping "$KEY_GRAVEACCENTTILDE" "$KEY_NONUSBACKSLASHPIPE"

}

device_internal_2019() {
  _set_product "$DEVICE_INTERNAL_2019"
}

device_internal_2021() {
  _set_product "$DEVICE_INTERNAL_2021"
}

device_rk61() {
  _set_product "$DEVICE_RK61"
}

device_rk61bt() {
  _set_product "$DEVICE_RK61BT"
}

device_gk87() {
  _set_product "$DEVICE_GK87"
}

device_rog() {
  _set_product "$DEVICE_ROG"
}

get_status() {
  _set_operation "get"
}

valid_options=$(declare -F | awk '{ print $3 }' | grep -v '^_' | sed -e 's/_/-/g' -e 's/^/--/' | sort | uniq)

args=$(echo "$@" | tr ' ' '\n' | sort | uniq | tr '\n' ' ')

for arg in $args; do
  if (echo "$valid_options" | grep -q -w -- "$arg"); then
    command=$(echo "$arg" | sed -e 's/^--//' -e 's/-/_/g')
    $command
  else
    echo "Invalid argument $arg ." 1>&2
    exit 1
  fi
done

# shellcheck disable=SC2046 # intended word splitting in line below
hidutil property $(_matching_argument) $(_property_argument)
