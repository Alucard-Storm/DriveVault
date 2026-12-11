package com.example.drivevault

import android.content.Context
import android.content.Intent

/** The "start a trip" request the home-screen widget and quick tile send to the app. */
object StartTrip {
    const val ACTION = "com.example.drivevault.START_TRIP"

    fun intent(context: Context): Intent =
        Intent(context, MainActivity::class.java)
            .setAction(ACTION)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
}
