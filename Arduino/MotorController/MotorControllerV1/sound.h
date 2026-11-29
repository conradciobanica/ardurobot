// This file is distributed under the MIT License <https://mit-license.org>

#pragma once

#include <Arduino.h>

struct Note {
  uint16_t frequency;
  uint16_t duration;
};

class SoundPlayer {
private:
  uint8_t _pin;
  const Note *_activeMelody = nullptr;
  uint8_t _activeMelodyLength = 0;
  uint8_t _currentNoteIndex = 0;
  unsigned long _noteStartedMillis = 0;

public:
  explicit SoundPlayer(uint8_t pin);

  void play(const Note *melody, uint8_t length);
  void update();
  void stop();
  bool isPlaying() const;
};
