// This file is distributed under the MIT License <https://mit-license.org>

#include "sound.h"

SoundPlayer::SoundPlayer(uint8_t pin) : _pin(pin) {}

void SoundPlayer::play(const Note *melody, uint8_t length) {
  if (!melody || length == 0) {
    stop();
    return;
  }

  _activeMelody = melody;
  _activeMelodyLength = length;
  _currentNoteIndex = 0;
  _noteStartedMillis = millis();

  tone(_pin, _activeMelody[0].frequency, _activeMelody[0].duration);
}

void SoundPlayer::update() {
  if (!_activeMelody) return;

  if (millis() - _noteStartedMillis < _activeMelody[_currentNoteIndex].duration) {
    return;
  }

  ++_currentNoteIndex;
  if (_currentNoteIndex < _activeMelodyLength) {
    _noteStartedMillis = millis();
    tone(_pin, _activeMelody[_currentNoteIndex].frequency, _activeMelody[_currentNoteIndex].duration);
  } else {
    stop();
  }
}

void SoundPlayer::stop() {
  noTone(_pin);
  _activeMelody = nullptr;
  _activeMelodyLength = 0;
  _currentNoteIndex = 0;
}

bool SoundPlayer::isPlaying() const {
  return _activeMelody != nullptr;
}
