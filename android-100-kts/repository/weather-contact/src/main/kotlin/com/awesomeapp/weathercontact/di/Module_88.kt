package com.awesomeapp.weathercontact.di

import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton
import com.awesomeapp.weathercontact.Viewmodel88_1
import com.awesomeapp.weathercontact.Activity88_2
import com.awesomeapp.weathercontact.Activity88_3
import com.awesomeapp.weathercontact.Fragment88_4
import com.awesomeapp.weathercontact.Repository88_5
import com.awesomeapp.metriccontact.Api76_6
import com.awesomeapp.analyticscontact.Api72_6
import com.awesomeapp.notecontact.Api84_6
import com.awesomeapp.synccontact.Api64_6
import com.awesomeapp.alarmcontact.Api80_6
import com.awesomeapp.notificationcontact.Api68_6
import com.awesomeapp.weathercontact.Api88_6

@Module
@InstallIn(SingletonComponent::class)
object Module_88 {
    @Provides
    @Singleton
    fun provideRepository88_5(
        api0: Api76_6 = Api76_6(),
        api1: Api72_6 = Api72_6(),
        api2: Api84_6 = Api84_6(),
        api3: Api64_6 = Api64_6(),
        api4: Api80_6 = Api80_6(),
        api5: Api68_6 = Api68_6()
    ): Repository88_5 {
        return Repository88_5(api0, 
        api1, 
        api2, 
        api3, 
        api4, 
        api5)
    }

    @Provides
    @Singleton
    fun provideApi88_6(): Api88_6 {
        return Api88_6()
    }
}