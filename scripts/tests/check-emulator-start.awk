BEGIN { status = 1 }
/^entry 0x/ && !found { found = 1; next }
found && NF {
    decided = 1
    if ($0 ~ /^ets /) {
        print "The chip reset before the OnStepX application-start signature" > "/dev/stderr"
    } else if ($0 == "MSG: OnStepX, application starting") {
        status = 0
    } else {
        print "Expected the OnStepX application-start signature, got: " $0 > "/dev/stderr"
    }
    exit
}
END {
    if (!decided) {
        print "No OnStepX application-start signature after ROM entry" > "/dev/stderr"
    }
    exit status
}
