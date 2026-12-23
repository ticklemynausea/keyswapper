#!/bin/bash

cd $(dirname $0)

./keystickr.sh --make-caps-lock-esc

#./keystickr.sh --device-gk87 --make-caps-lock-esc --swap-right-modifier-keys --make-application-right-gui # gk87 in mac mode
./keystickr.sh --device-gk87 --make-caps-lock-esc --swap-left-modifier-keys --make-application-right-gui # gk87 in normal mode

./keystickr.sh --device-rk61bt --make-caps-lock-esc --swap-left-modifier-keys --swap-mode-60-percent

./keystickr.sh --device-rk61 --make-caps-lock-esc --swap-left-modifier-keys --swap-mode-60-percent

./keystickr.sh --device-rog --make-caps-lock-esc --swap-left-modifier-keys --make-application-right-gui

./keystickr.sh --device-internal-2019 --make-caps-lock-esc --swap-mode-us-windows

./keystickr.sh --device-internal-2021 --make-caps-lock-esc --swap-mode-us-windows
