#!/bin/zsh --no-rcs

####################################################################################################
#
# Jamf PSSO Reminder Dialog
#
####################################################################################################
#
# Description
#
#   swiftDialog reminder for users to register with Platform SSO
#
####################################################################################################
#
# HISTORY
#
#   Version 1.0.0, 12.17.2026, Mike Fredette (@beatlemike)
#
####################################################################################################

####################################################################################################
#
# Global Variables
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Variable Types
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# swiftDialog binary and the command file it listens to
dialog_bin="/usr/local/bin/dialog"
dialog_command_file="/var/tmp/psso.log"

# Jamf-hosted image shown in the dialog
icon_url="https://use2.ics.services.jamfcloud.com/icon/hash_7e553fab17cdeb5ffc944426af407dc2206406c75fc93e71131685c80bcb6762"

# How long to wait for registration (30 × 10s = 5 min)
max_retries=30
retry_interval=10

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# User
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Get the logged in user and their home folder
logged_in_user=$(/usr/bin/stat -f %Su /dev/console)
user_home=$(/usr/bin/dscl . -read "/Users/$logged_in_user" NFSHomeDirectory | /usr/bin/awk '{print $2}')

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Use the user's Logs folder if someone's logged in, otherwise the system Logs folder
if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
	log_dir="/Library/Logs/ORG"
else
	log_dir="$user_home/Library/Logs/ORG"
fi
log_name="Jamf PSSO Reminder Dialog $(/bin/date "+%Y-%m-%d %H.%M.%S").log"
logfile="$log_dir/$log_name"

####################################################################################################
#
# Functions
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Logs a timestamped message to terminal
logMe() {
	local msg="$1"
	local notimestamp="$2"

	if [[ -z "$msg" || -n "$notimestamp" ]]; then
		echo "$msg"
		[[ -n "$logfile" ]] && echo "$msg" >> "$logfile"
		return
	fi

	local ts
	ts=$(date "+%b %e %T")

	echo "$ts $msg"
	[[ -n "$logfile" ]] && echo "$ts $msg" >> "$logfile"
}

# Logs a success message
logSuccess() {
	logMe "✅ $1"
}

# Logs a warning message
logWarn() {
	logMe "⚠️ $1"
}

# Logs an error message
logError() {
	logMe "❌ $1"
}

# Logs the closing banner and exits with the given code
exitScript() {
	logMe ""
	logMe "================================================================" "banner"
	if [[ "$1" -eq 0 ]]; then
		logMe " ✅ Jamf PSSO Reminder Dialog Complete" "banner"
	else
		logMe " ❌ Jamf PSSO Reminder Dialog Failed ($1)" "banner"
	fi
	logMe "================================================================" "banner"

	exit "$1"
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Platform SSO
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Returns true if PSSO registration is complete, otherwise false
getRegistration() {
	local registered

	# Pluck registrationCompleted out of the PSSO status
	registered=$(/usr/bin/app-sso platform -s 2>/dev/null \
		| /usr/bin/grep -m1 '"registrationCompleted"' \
		| /usr/bin/awk -F: '{ gsub(/[,[:space:]]/, "", $2); print $2 }')

	# No answer counts as not registered
	echo "${registered:-false}"
}

# Kills AppSSOAgent so it comes back with the registration notification
restartAppSSOAgent() {
	/usr/bin/pkill -9 AppSSOAgent 2>/dev/null
	/usr/bin/app-sso -l >/dev/null 2>&1
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# swiftDialog
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Shows the reminder dialog in the upper left with no buttons
showDialog() {
	# Start with a clean command file
	: > "$dialog_command_file"

	# Launch the dialog in the background so we can keep watching
	"$dialog_bin" \
		--commandfile "$dialog_command_file" \
		--title "Action Required" \
		--message "Click the Registration notification to finish setup. An authorized technician can assist if you have any issues." \
		--icon none \
		--image "$icon_url" \
		--position topleft \
		--quitkey X \
		--button1text none \
		--ontop \
		--width 450 --height 250 \
		>/dev/null 2>&1 &
}

# Tells the dialog to quit, then sweeps up any stragglers
closeDialog() {
	echo "quit:" > "$dialog_command_file"
	sleep 1
	/usr/bin/pkill -x Dialog 2>/dev/null
	/bin/rm -f "$dialog_command_file"
}

####################################################################################################
#
# Do The Thing
#
####################################################################################################

/bin/mkdir -p "$log_dir"
[[ "$log_dir" == "$user_home"* ]] && /usr/sbin/chown -R "$logged_in_user" "$log_dir"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Begin Log
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "================================================================" "banner"
logMe " Jamf PSSO Reminder Dialog" "banner"
logMe "================================================================" "banner"
logMe ""

# Nobody home, nobody to remind
if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
	logWarn "No user logged in, skipping reminder"
	exitScript 0
fi

logSuccess "Logged in user: $logged_in_user"
logSuccess "User home: $user_home"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Check Registration
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Check Registration" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# Already registered, nothing to do
if [[ "$(getRegistration)" == "true" ]]; then
	logSuccess "$logged_in_user is already registered with PSSO"
	exitScript 0
fi

logWarn "$logged_in_user is not registered with PSSO"

# Can't remind anyone without swiftDialog
if [[ ! -x "$dialog_bin" ]]; then
	logError "swiftDialog not found at $dialog_bin"
	exitScript 1
fi

logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Prompt User
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Prompt User" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# Put the reminder on screen
showDialog
logSuccess "Reminder dialog shown"

# Nudge AppSSOAgent to bring the registration notification back
restartAppSSOAgent
logSuccess "AppSSOAgent restarted"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Wait for Registration
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Wait for Registration" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

logMe "Waiting up to $(( max_retries * retry_interval ))s for registration…"

# Check every retry_interval until registered or out of retries
retries=0
until [[ "$(getRegistration)" == "true" ]] || (( retries >= max_retries )); do
	sleep "$retry_interval"
	(( retries++ ))
done

# Report how it went
if [[ "$(getRegistration)" == "true" ]]; then
	logSuccess "Registration completed after $(( retries * retry_interval ))s"
else
	logWarn "Timed out after $(( retries * retry_interval ))s"
fi

# Close up shop
closeDialog
logSuccess "Dialog closed"

####################################################################################################
#
# Exit
#
####################################################################################################

exitScript 0
