class_name Mouth
## 입 모양을 소리의 크기에서 만든다. 'Voice' 버스에서 나는 소리를 그대로 재므로 어떤 음성 엔진이든 상관없다.
## 낮은 소리가 크면 '아', 높은 소리가 크면 '이' 쪽으로 옮긴다.

const FLOOR := -46.0 # 이보다 작으면 다문다 (dB)
const FULL := -14.0
const OPEN := 0.85
const RISE := 32.0
const FALL := 16.0

var level := 0.0 # 0~1. 검증할 때 읽는다
var aa := 0.0
var ih := 0.0
var _bus: int
var _spectrum: AudioEffectSpectrumAnalyzerInstance

func _init() -> void:
	_bus = AudioServer.get_bus_index("Voice")
	var effect := AudioEffectSpectrumAnalyzer.new()
	effect.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_1024
	effect.buffer_length = 0.1
	AudioServer.add_bus_effect(_bus, effect)
	_spectrum = AudioServer.get_bus_effect_instance(_bus, AudioServer.get_bus_effect_count(_bus) - 1)

func update(dt: float) -> void:
	var peak := maxf(AudioServer.get_bus_peak_volume_left_db(_bus, 0), AudioServer.get_bus_peak_volume_right_db(_bus, 0))
	var want := clampf((peak - FLOOR) / (FULL - FLOOR), 0, 1) ** 1.4
	level = lerpf(level, want, 1 - exp(-dt * (RISE if want > level else FALL)))
	var low := _spectrum.get_magnitude_for_frequency_range(250, 1000).length()
	var high := _spectrum.get_magnitude_for_frequency_range(1800, 4000).length()
	var bright := clampf(high * 3.0 / maxf(low + high * 3.0, 1e-6), 0, 1)
	var k := 1 - exp(-dt * 18)
	aa = lerpf(aa, level * OPEN * (1 - bright * 0.6), k)
	ih = lerpf(ih, level * OPEN * bright * 0.6, k)
