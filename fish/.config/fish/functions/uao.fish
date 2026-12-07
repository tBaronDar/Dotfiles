function uao --description 'Unzip anf open a file'
    argparse h/help w/window -- $argv

    if set -q _flag_help
        echo "Usage: uao [options] <file>"
        return 0
    end

    set -l zip_file (find . -type f -name "*.zip" | fzf)
    if test -n "$zip_file"
        unzip $zip_file -d (basename $zip_file .zip)
        echo "Unzipped $zip_file to" (basename $zip_file .zip)"/"

        if set -q _flag_window
            echo "Opening in new window"
            open (basename $zip_file .zip)
        else
            echo "CDing into directory..."
            cd (basename $zip_file .zip)
            ls
        end
    end
end
