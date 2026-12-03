#!/bin/bash
# pp — spustit aktuální Processing skici (SNAP Processing 4.5.8 'processing cli').
# FIX (path problem): snap bin je /snap/bin, NE /var/lib/snapd/snap/bin.
#                     obchazet zastineny ~/bin/processing (Processing 3.5.4, pouziva processing-java).
SKETCH="$PWD"
OUTPUT=/tmp/processingMess/

killall processing 2>/dev/null || echo "No instances running, good."
mkdir -p "$OUTPUT"

# vybrat snap processing 4.x (nespolehat na PATH/shadow)
P=""
if [ -x /snap/bin/processing ]; then
  P=/snap/bin/processing
elif command -v snap >/dev/null 2>&1 && snap list processing >/dev/null 2>&1; then
  P=/snap/bin/processing
fi

if [ -z "$P" ]; then
  echo "pp: snap processing not found (/snap/bin/processing); PATH nema processing-cli." >&2
  cd "$SKETCH"
  exit 1
fi

# Snap Processing 4.5.8 + JOGL (P2D/P3D): jspawnhelper pod snapem vraci EACCES pri JOGL testDirExec;
# dokumentovana JVM volba FORK opravi P2D/P3D bez zasahu do snapu.
case " ${JAVA_TOOL_OPTIONS:-} " in
  *"-Djdk.lang.Process.launchMechanism="*) ;;
  *) export JAVA_TOOL_OPTIONS="${JAVA_TOOL_OPTIONS:+$JAVA_TOOL_OPTIONS }-Djdk.lang.Process.launchMechanism=FORK" ;;
esac

"$P" cli --sketch="$SKETCH" --output="$OUTPUT" --force --run
rc=$?
cd "$SKETCH"
exit "$rc"
