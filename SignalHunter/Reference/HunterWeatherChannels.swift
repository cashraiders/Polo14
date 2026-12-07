extension HunterChannelDirectory {
    static var weatherChannels: [HunterReferenceChannel] {
        [
            channel_weather_1(), channel_weather_2(), channel_weather_3(), channel_weather_4(),
            channel_weather_5(), channel_weather_6(), channel_weather_7(),
        ]
    }

    private static func channel_weather_1() -> HunterReferenceChannel {
        HunterReferenceChannel(plan: .weather, label: "NOAA Weather Radio", frequencyHz: 162400000)
    }

    private static func channel_weather_2() -> HunterReferenceChannel {
        HunterReferenceChannel(plan: .weather, label: "NOAA Weather Radio", frequencyHz: 162425000)
    }

    private static func channel_weather_3() -> HunterReferenceChannel {
        HunterReferenceChannel(plan: .weather, label: "NOAA Weather Radio", frequencyHz: 162450000)
    }

    private static func channel_weather_4() -> HunterReferenceChannel {
        HunterReferenceChannel(plan: .weather, label: "NOAA Weather Radio", frequencyHz: 162475000)
    }

    private static func channel_weather_5() -> HunterReferenceChannel {
        HunterReferenceChannel(plan: .weather, label: "NOAA Weather Radio", frequencyHz: 162500000)
    }

    private static func channel_weather_6() -> HunterReferenceChannel {
        HunterReferenceChannel(plan: .weather, label: "NOAA Weather Radio", frequencyHz: 162525000)
    }

    private static func channel_weather_7() -> HunterReferenceChannel {
        HunterReferenceChannel(plan: .weather, label: "NOAA Weather Radio", frequencyHz: 162550000)
    }

}
