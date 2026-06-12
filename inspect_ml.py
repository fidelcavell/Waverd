import coremltools as ct
model = ct.models.MLModel("PresentationCoach/Resources/silero/silero-vad-unified-v6.0.0.mlpackage")
print(model.get_spec().description)
