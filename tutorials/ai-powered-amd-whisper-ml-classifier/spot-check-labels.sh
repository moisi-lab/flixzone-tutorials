# Quick spot-check: listen to random samples
cd /opt/amd-service/data/labeled

# Play 10 random "human" samples
ls human/ | shuf | head -10 | while read f; do
    echo "Playing: human/$f"
    play "human/$f" 2>/dev/null
    read -p "Correct? (y/n/q): " answer
    if [ "$answer" = "n" ]; then
        echo "  → Moving to machine/"
        mv "human/$f" "machine/$f"
    elif [ "$answer" = "q" ]; then
        break
    fi
done

# Play 10 random "machine" samples
ls machine/ | shuf | head -10 | while read f; do
    echo "Playing: machine/$f"
    play "machine/$f" 2>/dev/null
    read -p "Correct? (y/n/q): " answer
    if [ "$answer" = "n" ]; then
        echo "  → Moving to human/"
        mv "machine/$f" "human/$f"
    elif [ "$answer" = "q" ]; then
        break
    fi
done
