# grimblast: screenshot tool with a fixed grammar.
#
# Hand-written because grimblast is a bash script with no completion of its own
# and no man page for fish to scrape, so both the terminal and the launcher
# would otherwise get nothing beyond a directory listing. The grammar is static
# (see `grimblast usage`), so describing it once covers both.
#
# Descriptions are given with -d: fish shows them in its pager, and
# `complete -C` emits them tab-separated, which is what the launcher helper
# reads as a row's subtext.

set -l actions copy save copysave edit check usage
set -l not_a_subcommand "not __fish_seen_subcommand_from $actions"
set -l takes_target "__fish_seen_subcommand_from copy copysave edit save"

# One `complete` per candidate: a single call keeps only the last -a/-d pair.

# Subcommands only make sense as the first argument.
complete -c grimblast -f -n "$not_a_subcommand" \
    -a copy -d "Copy the screenshot data into the clipboard"
complete -c grimblast -f -n "$not_a_subcommand" \
    -a save -d "Save the screenshot to a file, or - to pipe to stdout"
complete -c grimblast -f -n "$not_a_subcommand" \
    -a copysave -d "Copy the screenshot and save it to a file"
complete -c grimblast -f -n "$not_a_subcommand" \
    -a edit -d "Open the screenshot in your image editor (gimp by default)"
complete -c grimblast -f -n "$not_a_subcommand" \
    -a check -d "Verify the required tools are installed"
complete -c grimblast -f -n "$not_a_subcommand" \
    -a usage -d "Show the usage message"

# copy/copysave/edit take a target; save takes a target or a file to write.
complete -c grimblast -f -n "$takes_target" \
    -a active -d "Currently active window"
complete -c grimblast -f -n "$takes_target" \
    -a screen -d "All visible outputs"
complete -c grimblast -f -n "$takes_target" \
    -a output -d "Currently active output"
complete -c grimblast -f -n "$takes_target" \
    -a area -d "Manually select a region or window"

complete -c grimblast -n "__fish_seen_subcommand_from save" -F

complete -c grimblast -s n -l notify -d "Send a notification on completion"
complete -c grimblast -s o -l openparentdir -d "Open the parent directory afterwards"
complete -c grimblast -s e -l expire-time -r -d "Notification expire time in ms"
complete -c grimblast -s c -l cursor -d "Include the cursor"
complete -c grimblast -s f -l freeze -d "Freeze the screen before selecting"
complete -c grimblast -s w -l wait -r -d "Wait N seconds before capturing"
complete -c grimblast -s s -l scale -r -d "Scale the output"
complete -c grimblast -s t -l filetype -r -a "png jpg" -d "Output file type"
