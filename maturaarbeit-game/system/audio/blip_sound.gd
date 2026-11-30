class_name BlipSound
extends RefCounted


# ==========================================
# SOUND GENERATION
# ==========================================

static func create(
	frequency: float = 981.0,
	duration: float = 0.05
) -> AudioStreamWAV:
	const SAMPLE_RATE := 22050

	var sample_count := maxi(
		1, int(SAMPLE_RATE * duration)
	)

	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)

	for i in range(sample_count):
		var t := float(i) / float(SAMPLE_RATE)

		var envelope := (
			1.0 - float(i) / float(sample_count)
		)

		var wave := sin(TAU * frequency * t)

		var sample := int(
			wave
			* envelope
			* 0.25
			* 32767.0
		)

		pcm.encode_s16(i * 2, sample)

	var stream := AudioStreamWAV.new()

	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = pcm

	return stream
