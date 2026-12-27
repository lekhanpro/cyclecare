package com.lekhanpro.cyclecare.health

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.activity.ComponentActivity
import androidx.activity.result.ActivityResultLauncher
import androidx.annotation.RequiresApi
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.changes.DeletionChange
import androidx.health.connect.client.changes.UpsertionChange
import androidx.health.connect.client.records.BasalBodyTemperatureRecord
import androidx.health.connect.client.records.BodyTemperatureRecord
import androidx.health.connect.client.records.CervicalMucusRecord
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.HydrationRecord
import androidx.health.connect.client.records.MenstruationFlowRecord
import androidx.health.connect.client.records.MenstruationPeriodRecord
import androidx.health.connect.client.records.OvulationTestRecord
import androidx.health.connect.client.records.Record
import androidx.health.connect.client.records.SexualActivityRecord
import androidx.health.connect.client.records.SleepSessionRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.records.WeightRecord
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.request.AggregateGroupByPeriodRequest
import androidx.health.connect.client.request.ChangesTokenRequest
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import androidx.health.connect.client.units.Temperature
import androidx.health.connect.client.units.Volume
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.time.Instant
import java.time.LocalDate
import java.time.Period
import java.time.ZoneOffset
import kotlin.reflect.KClass
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * Hands Health Connect to Dart, which has every rule (see
 * lib/features/health_connect). This side only asks, translates and answers. It
 * runs while the activity is open and keeps nothing.
 *
 * Create it before the activity starts: the permission question is registered
 * here. Only on Android 9 and later, where Health Connect exists; the client
 * library must not be touched below that (see the manifest).
 */
@RequiresApi(Build.VERSION_CODES.P)
class HealthConnectBridge(private val activity: ComponentActivity) :
    MethodChannel.MethodCallHandler {

    private var channel: MethodChannel? = null
    private var scope: CoroutineScope? = null
    private var asking: MethodChannel.Result? = null

    private val question: ActivityResultLauncher<Set<String>> =
        activity.registerForActivityResult(
            PermissionController.createRequestPermissionResultContract()
        ) { granted ->
            val result = asking ?: return@registerForActivityResult
            asking = null
            // What is granted now, not only what this question added.
            answer(result) {
                client().permissionController.getGrantedPermissions().toList()
                    .ifEmpty { granted.toList() }
            }
        }

    private fun client() = HealthConnectClient.getOrCreate(activity.applicationContext)

    fun attach(messenger: BinaryMessenger) {
        scope = MainScope()
        channel = MethodChannel(messenger, CHANNEL).also { it.setMethodCallHandler(this) }
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
        scope?.cancel()
        scope = null
        asking = null
    }

    private fun answer(result: MethodChannel.Result, work: suspend () -> Any?) {
        val running = scope ?: return result.error("unavailable", null, null)
        running.launch {
            try {
                result.success(work())
            } catch (e: SecurityException) {
                result.error("permission", null, null)
            } catch (e: Exception) {
                // Nothing about the records may end up in a log.
                result.error("unavailable", e.javaClass.simpleName, null)
            }
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "access" -> result.success(access())
            "package" -> result.success(activity.packageName)
            "granted" -> answer(result) {
                client().permissionController.getGrantedPermissions().toList()
            }
            "request" -> request(call.arguments<List<String>>().orEmpty(), result)
            "read" -> answer(result) {
                read(call.argument<List<String>>("kinds").orEmpty(), call.time("since"))
            }
            "changes" -> answer(result) { changes(call.argument<String>("token")!!) }
            "steps" -> answer(result) {
                steps(
                    LocalDate.parse(call.argument<String>("from")!!),
                    LocalDate.parse(call.argument<String>("to")!!)
                )
            }
            "write" -> answer(result) {
                client().insertRecords(
                    call.arguments<List<Map<String, Any?>>>().orEmpty().map(::recordOf)
                )
                true
            }
            "remove" -> answer(result) {
                client().deleteRecords(
                    KINDS.getValue(call.argument<String>("kind")!!),
                    emptyList(),
                    call.argument<List<String>>("ids").orEmpty()
                )
                true
            }
            "removeAll" -> answer(result) {
                // An app can only delete what it wrote itself.
                for (kind in call.arguments<List<String>>().orEmpty()) {
                    client().deleteRecords(
                        KINDS.getValue(kind),
                        TimeRangeFilter.after(Instant.EPOCH)
                    )
                }
                true
            }
            "open" -> result.success(open())
            else -> result.notImplemented()
        }
    }

    private fun access(): String =
        when (HealthConnectClient.getSdkStatus(activity.applicationContext)) {
            HealthConnectClient.SDK_AVAILABLE -> "ready"
            HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> "needsApp"
            else -> "unsupported"
        }

    private fun request(permissions: List<String>, result: MethodChannel.Result) {
        if (asking != null) return result.error("unavailable", "Already asking", null)
        asking = result
        try {
            question.launch(permissions.toSet())
        } catch (e: ActivityNotFoundException) {
            asking = null
            result.error("unavailable", null, null)
        }
    }

    private fun open(): Boolean {
        val intents = listOf(
            Intent(HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS),
            Intent(Intent.ACTION_VIEW).setPackage("com.android.vending").setData(
                Uri.parse(
                    "market://details?id=com.google.android.apps.healthdata" +
                        "&url=healthconnect%3A%2F%2Fonboarding"
                )
            )
        )
        for (intent in if (access() == "ready") intents else intents.reversed()) {
            try {
                activity.startActivity(intent)
                return true
            } catch (e: ActivityNotFoundException) {
                continue
            }
        }
        return false
    }

    // ── Reading ─────────────────────────────────────────────────────────────

    private suspend fun read(kinds: List<String>, since: Instant): Map<String, Any?> {
        val types = kinds.map(KINDS::getValue)
        // The token first, so nothing falls between it and the reading.
        val token = client().getChangesToken(ChangesTokenRequest(types.toSet()))
        val records = types.flatMap { readAll(it, since) }
        return mapOf("records" to translated(records), "token" to token)
    }

    private suspend fun <T : Record> readAll(type: KClass<T>, since: Instant): List<Record> {
        val all = mutableListOf<Record>()
        var page: String? = null
        do {
            val response = client().readRecords(
                ReadRecordsRequest(type, TimeRangeFilter.after(since), pageToken = page)
            )
            all += response.records
            page = response.pageToken
        } while (!page.isNullOrEmpty())
        return all
    }

    private suspend fun changes(from: String): Map<String, Any?> {
        // By id, so that the last word about a record is the one that counts.
        val upserted = linkedMapOf<String, Record>()
        val deleted = linkedSetOf<String>()
        var token = from
        do {
            val response = client().getChanges(token)
            if (response.changesTokenExpired) return mapOf("expired" to true)
            for (change in response.changes) {
                when (change) {
                    is UpsertionChange -> {
                        deleted.remove(change.record.metadata.id)
                        upserted[change.record.metadata.id] = change.record
                    }
                    is DeletionChange -> {
                        upserted.remove(change.recordId)
                        deleted.add(change.recordId)
                    }
                }
            }
            token = response.nextChangesToken
        } while (response.hasMore)
        return mapOf(
            "records" to translated(upserted.values),
            "deleted" to deleted.toList(),
            "token" to token
        )
    }

    /** Added up by Health Connect, which knows which app to believe. */
    private suspend fun steps(from: LocalDate, to: LocalDate): List<Map<String, Any?>> =
        client().aggregateGroupByPeriod(
            AggregateGroupByPeriodRequest(
                setOf(StepsRecord.COUNT_TOTAL),
                TimeRangeFilter.between(from.atStartOfDay(), to.plusDays(1).atStartOfDay()),
                Period.ofDays(1)
            )
        ).mapNotNull { day ->
            day.result[StepsRecord.COUNT_TOTAL]?.let { count ->
                mapOf(
                    "day" to day.startTime.toLocalDate().toString(),
                    "count" to count,
                    "app" to day.result.dataOrigins
                        .mapNotNull { nameOf(it.packageName) }
                        .joinToString(", ")
                        .ifEmpty { null }
                )
            }
        }

    private suspend fun translated(records: Collection<Record>) =
        withContext(Dispatchers.Default) {
            val names = mutableMapOf<String, String?>()
            records.mapNotNull { record ->
                val origin = record.metadata.dataOrigin.packageName
                map(record)?.plus(
                    mapOf(
                        "id" to record.metadata.id,
                        "clientId" to record.metadata.clientRecordId,
                        "package" to origin,
                        "app" to names.getOrPut(origin) { nameOf(origin) }
                    )
                )
            }
        }

    /** The name of another app. Null when Android does not show it to us. */
    private fun nameOf(packageName: String): String? = try {
        val manager = activity.packageManager
        manager.getApplicationLabel(manager.getApplicationInfo(packageName, 0)).toString()
    } catch (e: Exception) {
        null
    }

    private fun moment(kind: String, time: Instant, offset: ZoneOffset?, value: Double) =
        mapOf(
            "kind" to kind,
            "start" to time.toEpochMilli(),
            "startOffset" to offset?.totalSeconds,
            "value" to value
        )

    private fun span(
        kind: String,
        start: Instant,
        startOffset: ZoneOffset?,
        end: Instant,
        endOffset: ZoneOffset?,
        value: Double
    ) = moment(kind, start, startOffset, value) + mapOf(
        "end" to end.toEpochMilli(),
        "endOffset" to endOffset?.totalSeconds
    )

    private fun map(r: Record): Map<String, Any?>? = when (r) {
        is MenstruationFlowRecord -> moment("flow", r.time, r.zoneOffset, r.flow.toDouble())
        is MenstruationPeriodRecord ->
            span("period", r.startTime, r.startZoneOffset, r.endTime, r.endZoneOffset, 0.0)
        is BasalBodyTemperatureRecord ->
            moment("basalTemperature", r.time, r.zoneOffset, r.temperature.inCelsius)
        is BodyTemperatureRecord ->
            moment("bodyTemperature", r.time, r.zoneOffset, r.temperature.inCelsius)
        is CervicalMucusRecord ->
            moment("cervicalMucus", r.time, r.zoneOffset, r.appearance.toDouble())
        is OvulationTestRecord ->
            moment("ovulationTest", r.time, r.zoneOffset, r.result.toDouble())
        is SexualActivityRecord ->
            moment("sexualActivity", r.time, r.zoneOffset, r.protectionUsed.toDouble())
        is SleepSessionRecord -> span(
            "sleep", r.startTime, r.startZoneOffset, r.endTime, r.endZoneOffset, asleep(r)
        )
        is ExerciseSessionRecord -> span(
            "exercise", r.startTime, r.startZoneOffset, r.endTime, r.endZoneOffset,
            r.exerciseType.toDouble()
        )
        is HydrationRecord -> span(
            "hydration", r.startTime, r.startZoneOffset, r.endTime, r.endZoneOffset,
            r.volume.inMilliliters
        )
        is WeightRecord -> moment("weight", r.time, r.zoneOffset, r.weight.inKilograms)
        else -> null
    }

    /** Milliseconds asleep: the night without the time awake or out of bed. */
    private fun asleep(night: SleepSessionRecord): Double {
        val awake = night.stages.filter {
            it.stage == SleepSessionRecord.STAGE_TYPE_AWAKE ||
                it.stage == SleepSessionRecord.STAGE_TYPE_AWAKE_IN_BED ||
                it.stage == SleepSessionRecord.STAGE_TYPE_OUT_OF_BED
        }.sumOf { it.endTime.toEpochMilli() - it.startTime.toEpochMilli() }
        val whole = night.endTime.toEpochMilli() - night.startTime.toEpochMilli()
        return (whole - awake).coerceAtLeast(0).toDouble()
    }

    // ── Writing ─────────────────────────────────────────────────────────────

    private fun recordOf(map: Map<String, Any?>): Record {
        fun number(key: String) = (map.getValue(key) as Number)
        fun time(key: String) = Instant.ofEpochMilli(number(key).toLong())
        fun offset(key: String) = ZoneOffset.ofTotalSeconds(number(key).toInt())
        val value = number("value").toDouble()
        // Writing the same id again, with a later version, replaces the record.
        val metadata = Metadata.manualEntry(
            clientRecordId = map.getValue("clientId") as String,
            clientRecordVersion = number("version").toLong()
        )
        return when (val kind = map.getValue("kind")) {
            "flow" -> MenstruationFlowRecord(
                time = time("start"),
                zoneOffset = offset("startOffset"),
                flow = value.toInt(),
                metadata = metadata
            )
            "period" -> MenstruationPeriodRecord(
                startTime = time("start"),
                startZoneOffset = offset("startOffset"),
                endTime = time("end"),
                endZoneOffset = offset("endOffset"),
                metadata = metadata
            )
            "basalTemperature" -> BasalBodyTemperatureRecord(
                time = time("start"),
                zoneOffset = offset("startOffset"),
                temperature = Temperature.celsius(value),
                metadata = metadata
            )
            "hydration" -> HydrationRecord(
                startTime = time("start"),
                startZoneOffset = offset("startOffset"),
                endTime = time("end"),
                endZoneOffset = offset("endOffset"),
                volume = Volume.milliliters(value),
                metadata = metadata
            )
            else -> throw IllegalArgumentException("Not written: $kind")
        }
    }

    private fun MethodCall.time(key: String): Instant =
        Instant.ofEpochMilli(argument<Number>(key)!!.toLong())

    companion object {
        const val CHANNEL = "com.lekhanpro.cyclecare/health_connect"

        /** By the names in lib/features/health_connect/domain/phone_record.dart. */
        private val KINDS: Map<String, KClass<out Record>> = mapOf(
            "flow" to MenstruationFlowRecord::class,
            "period" to MenstruationPeriodRecord::class,
            "basalTemperature" to BasalBodyTemperatureRecord::class,
            "bodyTemperature" to BodyTemperatureRecord::class,
            "cervicalMucus" to CervicalMucusRecord::class,
            "ovulationTest" to OvulationTestRecord::class,
            "sexualActivity" to SexualActivityRecord::class,
            "sleep" to SleepSessionRecord::class,
            "exercise" to ExerciseSessionRecord::class,
            "hydration" to HydrationRecord::class,
            "weight" to WeightRecord::class
        )
    }
}
