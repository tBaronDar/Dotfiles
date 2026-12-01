function uao --description 'Unzip anf open a file'
    argparse h/help w/window -- $argv

    if set -q _flag_help
        echo "Usage: uao [options] <file>"
        return 0
    end

    # if test (count $argv) -ne 1
    #     echo "Error: Please provide a file to unzip and open."
    #     return 1
    # end

    set -l zip_file (find . -type f -name "*.zip" | fzf)
    if test -n "$zip_file"
        unzip $zip_file
        open (basename $zip_file .zip)
    end
end
