package com.example.coleta_gps

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var permissionReply: MethodChannel.Result? = null
    private val requestCode = 705
    private val channelId = "rotalimpa_teste_proximidade"
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "br.com.rotalimpa/notificacoes").setMethodCallHandler { call, result ->
            when (call.method) {
                "checkPermission" -> result.success(notificationEnabled("rotalimpa_coleta"))
                "openNotificationSettings" -> {
                    try {
                        val settings = if (Build.VERSION.SDK_INT >= 26) {
                            Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName)
                        } else {
                            Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                                .setData(android.net.Uri.parse("package:$packageName"))
                        }
                        startActivity(settings)
                        result.success(true)
                    } catch (e: Exception) { result.error("settings", "Abra as configurações do Android para conferir os avisos.", null) }
                }
                "requestPermission" -> {
                    if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                        if (permissionReply != null) result.error("busy", "Pedido de permissão em andamento.", null)
                        else {
                            permissionReply = result
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), requestCode)
                        }
                    } else result.success(notificationEnabled(null))
                }
                "showCollectionAlert" -> {
                    val stage = call.argument<String>("stage")
                    val key = call.argument<String>("key")
                    val simulationPrefix = if (call.argument<Boolean>("simulation") == true) "[SIMULAÇÃO] " else ""
                    val realChannel = "rotalimpa_coleta"
                    if (key.isNullOrBlank() || key.length > 512 || stage !in listOf("started", "approaching", "imminent", "passed")) {
                        result.error("invalid", "Aviso de coleta inválido.", null)
                    } else if (!notificationEnabled("rotalimpa_coleta")) result.success(false)
                    else try {
                        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
                        if (Build.VERSION.SDK_INT >= 26) manager.createNotificationChannel(NotificationChannel(realChannel, "Avisos de coleta", NotificationManager.IMPORTANCE_HIGH))
                        if (Build.VERSION.SDK_INT >= 26 && manager.getNotificationChannel(realChannel)?.importance == NotificationManager.IMPORTANCE_NONE) {
                            result.success(false)
                        } else {
                            val digest = java.security.MessageDigest.getInstance("SHA-256").digest(key.toByteArray()).joinToString("") { "%02x".format(it) }
                            val prefs = getSharedPreferences("collection_alerts", MODE_PRIVATE)
                            if (prefs.contains(digest)) result.success(true)
                            else {
                                val launch = Intent(this, MainActivity::class.java).apply { flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP }
                                val pending = PendingIntent.getActivity(this, 706, launch, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
                                val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, realChannel) else Notification.Builder(this)
                                val notificationId = when(stage) { "started" -> 706; "approaching" -> 707; "imminent" -> 708; else -> 709 }
                                manager.notify(notificationId, builder.setSmallIcon(android.R.drawable.ic_dialog_info)
                                    .setContentTitle(simulationPrefix + when(stage) { "started" -> "Coleta iniciada"; "approaching" -> "Acompanhe o caminhão"; "imminent" -> "Prepare seu lixo"; else -> "A coleta passou pelo seu ponto" })
                                    .setContentText(when(stage) { "started" -> "O caminhão iniciou a rota que atende ao seu ponto."; "approaching" -> "A localização em tempo real já está disponível no Rota Limpa."; "imminent" -> "O caminhão está próximo e passará em breve pelo seu ponto."; else -> "Abra o Rota Limpa e conte como foi a coleta de hoje." })
                                    .setContentIntent(pending).setAutoCancel(true).setPriority(Notification.PRIORITY_HIGH).build())
                                val edit = prefs.edit()
                                if (prefs.all.size >= 256) prefs.all.entries.sortedBy { (it.value as? Long) ?: 0L }.take(64).forEach { edit.remove(it.key) }
                                edit.putLong(digest, System.currentTimeMillis()).apply()
                                result.success(true)
                            }
                        }
                    } catch (e: Exception) { result.error("notification", "Não foi possível mostrar o aviso.", null) }
                }
                "showApproach" -> {
                    if (!notificationEnabled()) result.success(false)
                    else {
                        try {
                            val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
                            if (Build.VERSION.SDK_INT >= 26) manager.createNotificationChannel(NotificationChannel(channelId, "Testes de proximidade", NotificationManager.IMPORTANCE_HIGH))
                            val stage = call.argument<String>("stage") ?: "approaching"
                            val deviceTest = call.argument<Boolean>("deviceTest") == true
                            val launch = Intent(this, MainActivity::class.java).apply { flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP }
                            val pending = PendingIntent.getActivity(this, 705, launch, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
                            val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, channelId) else Notification.Builder(this)
                            val notification = builder.setSmallIcon(android.R.drawable.ic_dialog_info)
                                .setContentTitle(if (deviceTest) "Rota Limpa • teste de notificação" else when (stage) { "started" -> "[SIMULAÇÃO] Coleta iniciada"; "imminent" -> "[SIMULAÇÃO] Caminhão quase chegando"; "passed" -> "[SIMULAÇÃO] Caminhão passou pelo ponto"; else -> "[SIMULAÇÃO] Caminhão se aproximando" })
                                .setContentText(if (deviceTest) "Este aparelho pode receber avisos de proximidade." else when (stage) { "started" -> "O caminhão simulado iniciou o percurso que atende ao seu ponto."; "imminent" -> "O caminhão simulado está quase no seu ponto de coleta."; "passed" -> "Teste concluído. Abra a simulação para responder ao feedback local."; else -> "Você já pode acompanhar o caminhão no aplicativo aberto." })
                                .setContentIntent(pending).setAutoCancel(true).setPriority(Notification.PRIORITY_HIGH).build()
                            val testId = if (deviceTest) 705 else when (stage) { "started" -> 710; "imminent" -> 712; "passed" -> 713; else -> 711 }
                            manager.notify(testId, notification)
                            result.success(true)
                        } catch (e: Exception) { result.error("notification", "Não foi possível mostrar a notificação.", null) }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
    private fun notificationEnabled(selectedChannel: String? = channelId): Boolean {
        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 24 && !manager.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT >= 26 && selectedChannel != null && manager.getNotificationChannel(selectedChannel)?.importance == NotificationManager.IMPORTANCE_NONE) return false
        return true
    }
    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(code, permissions, grantResults)
        if (code == requestCode) {
            permissionReply?.success(notificationEnabled(null))
            permissionReply = null
        }
    }
    override fun onDestroy() {
        permissionReply?.success(false); permissionReply = null
        super.onDestroy()
    }
}
