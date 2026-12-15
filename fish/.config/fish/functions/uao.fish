function uao --description 'Unzip a file, cd into it, and optionally open it in the file manager'
    argparse h/help w/window -- $argv
    or return 1

    if not test -e fzf
        echo "Error: fzf is not installed. Please install fzf to use this function." >&2
        return 1
    end

    if set -q _flag_help
        echo "Usage: uao [-w|--window] <zip-file>"
        return 0
    end

    set -l zip_file (find . -type f -name "*.zip" | fzf)
    if test -n "$zip_file"
        set -l dir_name (basename "$zip_file" .zip)
        unzip -q "$zip_file" -d "$dir_name"
        echo "Unzipped $zip_file to $dir_name"

        if set -q _flag_window
            echo "Opening $dir_name in file manager..."
            switch (uname)
                case Darwin
                    open .
                case Linux
                    xdg-open .
                case '*'
                    echo "Error: Unsupported OS." >&2
                    return 1
            end
        else
            echo "Changing directory into $dir_name..."
            cd "$dir_name"
            ls
        end
    else
        echo "No zip file selected."
        return 1
    end
end
