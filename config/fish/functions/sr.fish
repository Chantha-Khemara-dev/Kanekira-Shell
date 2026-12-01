function sr
    if type -q ui-restart
        ui-restart
    else
        "$HOME/.local/bin/hypr-ui-cmd.sh" restart
    end
end
