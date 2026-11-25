function uao --description 'Unzip a file, cd into it, and optionally open it in the file manager'
    # -w/--window sets $_flag_window; -h/--help sets $_flag_help.
    # argparse strips the flags, so $argv holds only the positional args.
    argparse h/help w/window -- $argv
    or return 1

    if set -q _flag_help
        echo "Usage: uao [-w|--window] <zip-file>"
        return 0
    end

    if test (count $argv) -ne 1
        echo "Usage: uao [-w|--window] <zip-file>" >&2
        return 1
    end

    set -l zip_file $argv[1]
    if not test -f $zip_file
        echo "Error: File '$zip_file' does not exist." >&2
        return 1
    end

    set -l output_dir (basename $zip_file .zip)
    mkdir -p $output_dir
    or return 1

    if not unzip -q $zip_file -d $output_dir
        echo "Error: Failed to unzip '$zip_file'." >&2
        return 1
    end

    cd $output_dir
    or return 1

    if set -q _flag_window
        switch (uname)
            case Darwin
                open .
            case Linux
                xdg-open .
            case '*'
                echo "Error: Unsupported OS." >&2
                return 1
        end
    end
end
