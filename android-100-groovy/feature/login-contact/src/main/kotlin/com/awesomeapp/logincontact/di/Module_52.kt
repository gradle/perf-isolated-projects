package com.awesomeapp.logincontact.di

import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton
import com.awesomeapp.logincontact.Viewmodel52_1
import com.awesomeapp.logincontact.Activity52_2
import com.awesomeapp.logincontact.Activity52_3
import com.awesomeapp.logincontact.Fragment52_4
import com.awesomeapp.logincontact.Repository52_5
import com.awesomeapp.report.Api24_6
import com.awesomeapp.identity.Api4_6
import com.awesomeapp.setting.Api20_6
import com.awesomeapp.timer.Api32_6
import com.awesomeapp.search.Api12_6
import com.awesomeapp.share.Api16_6
import com.awesomeapp.task.Api28_6
import com.awesomeapp.profile.Api8_6
import com.awesomeapp.todo.Api36_6
import com.awesomeapp.logincontact.Api52_6

@Module
@InstallIn(SingletonComponent::class)
object Module_52 {
    @Provides
    @Singleton
    fun provideRepository52_5(
        api0: Api24_6 = Api24_6(),
        api1: Api4_6 = Api4_6(),
        api2: Api20_6 = Api20_6(),
        api3: Api32_6 = Api32_6(),
        api4: Api12_6 = Api12_6(),
        api5: Api16_6 = Api16_6(),
        api6: Api28_6 = Api28_6(),
        api7: Api8_6 = Api8_6(),
        api8: Api36_6 = Api36_6()
    ): Repository52_5 {
        return Repository52_5(api0, 
        api1, 
        api2, 
        api3, 
        api4, 
        api5, 
        api6, 
        api7, 
        api8)
    }

    @Provides
    @Singleton
    fun provideApi52_6(): Api52_6 {
        return Api52_6()
    }
}