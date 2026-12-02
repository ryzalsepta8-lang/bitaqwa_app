import 'package:flutter/material.dart';
import '../../services/weather_service.dart';

class WeatherCard extends StatelessWidget {
  final WeatherData data;

  const WeatherCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Text(data.emoji, style: const TextStyle(fontSize: 44)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "${data.temperature.round()}°C",
                  style: const TextStyle(
                    fontFamily: 'PoppinsBold',
                    fontSize: 24,
                  ),
                ),
                Text(
                  data.description,
                  style: const TextStyle(
                    fontFamily: 'PoppinsMedium',
                    fontSize: 13,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (data.tempMax != null && data.tempMin != null)
                Text(
                  "↑${data.tempMax!.round()}°  ↓${data.tempMin!.round()}°",
                  style: const TextStyle(
                    fontFamily: 'PoppinsMedium',
                    fontSize: 12,
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                "💧 ${data.humidity}%",
                style: const TextStyle(fontSize: 12),
              ),
              Text(
                "💨 ${data.windSpeed.round()} km/j",
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}