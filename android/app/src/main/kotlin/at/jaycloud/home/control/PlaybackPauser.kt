package at.jaycloud.home.control

import android.content.ComponentName
import android.content.Context
import android.media.session.MediaController
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.util.Log

/**
 * Leerer Benachrichtigungs-Listener: Android gibt die Mediensteuerung anderer Apps nur
 * frei, wenn die App "Benachrichtigungszugriff" hat. Benachrichtigungen werden nicht gelesen.
 */
class MediaAccessService : NotificationListenerService()

/**
 * Pausiert laufende Wiedergabe waehrend der Tuerglocken-Meldung und setzt sie danach fort.
 *
 * Grund: Auf manchen Fernsehern (TCL, optischer Ausgang) fehlt bei 5.1-Ton der Center, sobald
 * neben dem Film irgendein zweiter Ton lief. Erst wenn die Film-App ihren Tonkanal neu oeffnet,
 * stimmt der Ton wieder; Pause allein reicht nicht. Deshalb springt [resume] etwas zurueck.
 */
object PlaybackPauser {
    private const val TAG = "HomeControl"
    private const val SEEK_BACK_MS = 1500L

    private var paused: List<MediaController> = emptyList()

    fun hasAccess(context: Context): Boolean =
        Settings.Secure.getString(context.contentResolver, "enabled_notification_listeners")
            ?.split(':')
            ?.any { ComponentName.unflattenFromString(it)?.packageName == context.packageName } == true

    /** Pausiert, was gerade laeuft. @return true, wenn (weiterhin) etwas von uns pausiert ist. */
    fun pause(context: Context): Boolean {
        // Zweites Laeuten waehrend der Meldung: gemerkte Wiedergabe behalten.
        if (paused.isNotEmpty()) return true
        paused = try {
            context.getSystemService(MediaSessionManager::class.java)
                .getActiveSessions(ComponentName(context, MediaAccessService::class.java))
                .filter {
                    it.playbackState?.state == PlaybackState.STATE_PLAYING &&
                        // Nicht pausieren, was auf einem anderen Geraet laeuft (Cast).
                        it.playbackInfo?.playbackType != MediaController.PlaybackInfo.PLAYBACK_TYPE_REMOTE
                }
        } catch (_: SecurityException) {
            emptyList() // kein Benachrichtigungszugriff -> Gong nur mit Ducking
        }
        paused.forEach { it.transportControls.pause() }
        if (paused.isNotEmpty()) Log.i(TAG, "Pausiert: ${paused.map { it.packageName }}")
        return paused.isNotEmpty()
    }

    /** Setzt fort, was [pause] angehalten hat. [reopenAudio]: es lief ein Gong, Tonkanal neu oeffnen lassen. */
    fun resume(reopenAudio: Boolean) {
        val list = paused
        paused = emptyList()
        for (c in list) {
            val state = c.playbackState ?: continue
            // Inzwischen beendet (z. B. App verlassen)? Dann nicht wieder starten.
            if (state.state == PlaybackState.STATE_NONE || state.state == PlaybackState.STATE_STOPPED) continue
            if (reopenAudio && state.actions and PlaybackState.ACTION_SEEK_TO != 0L) {
                c.transportControls.seekTo((currentPosition(state) - SEEK_BACK_MS).coerceAtLeast(0))
            }
            c.transportControls.play()
        }
    }

    private fun currentPosition(s: PlaybackState): Long =
        if (s.state != PlaybackState.STATE_PLAYING) s.position
        else s.position + ((android.os.SystemClock.elapsedRealtime() - s.lastPositionUpdateTime) * s.playbackSpeed).toLong()
}
