package android.content

// JVM-only substitute for the subset of Android preferences used by AlarmStorage.
// This does not simulate Android alarm delivery or service lifecycle.
class Context(val preferences: MemoryPreferences = MemoryPreferences()) {
    fun getSharedPreferences(name: String, mode: Int): MemoryPreferences = preferences
    companion object { const val MODE_PRIVATE = 0 }
}
class MemoryPreferences {
    private val values = mutableMapOf<String, String>()
    var failCommit = false
    fun getString(key: String, fallback: String?): String? = values[key] ?: fallback
    fun edit() = Editor()
    inner class Editor {
        private val changes = mutableMapOf<String, String?>()
        fun putString(key: String, value: String): Editor = apply { changes[key] = value }
        fun remove(key: String): Editor = apply { changes[key] = null }
        fun commit(): Boolean {
            if (failCommit) return false
            changes.forEach { (key, value) ->
                if (value == null) values.remove(key) else values[key] = value
            }
            return true
        }
    }
}
