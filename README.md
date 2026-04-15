# SLD Assistant

SLD Assistant is a mobile-first screening app for early identification of learning difficulty markers. It is designed for structured learner screening, adaptive task delivery, AI-assisted analysis, and exportable reports.

## What the app does

- Creates learner profiles
- Runs SLD screening sessions
- Adapts questions based on performance
- Supports oral reading, decoding, handwriting, attention, executive function, inference, and emotional readiness modules
- Uses on-device Gemma 3n where available
- Generates clinical-style reports with scoring, insights, recommendations, and action plans
- Exports reports as PDF or text

## Main workflow

1. Open the app.
2. Choose or create a learner profile.
3. Start a screening session.
4. Complete the requested module tasks.
5. Review the report and export it if needed.

## Key screens

### Home

The home screen is the starting point. It shows the screening workspace, learner summary, and quick access to reports and AI model settings.

### Learner profiles

Use this screen to:

- create a new learner
- open an existing learner
- review saved profile information
- access previous screening results

### Screening workspace

This is the core of the app. It contains the assessment modules and adaptive screening flow.

### AI settings

Use this screen to:

- pick a local Gemma 3n model file
- load or reload the model
- check whether the AI engine is ready

## Screening modules

The app includes these module families:

- Reading Fluency
- Visual Discrimination
- Pseudoword Decoding
- RAN
- Morphology
- Working Memory
- Handwriting
- Attention
- Executive Function
- Inference
- Multisensory
- Emotional Check-In

## How to use each module

### Reading Fluency

Learners read a passage aloud, then answer a question. The app captures spoken response and analyzes the result.

### Pseudoword Decoding

Learners build a made-up word by tapping sound chunks. This avoids depending on speech recognition for nonsense words.

### RAN

Learners recite the sequence aloud. The response is captured by speech recognition and scored for speed and accuracy.

### Handwriting

Learners write or capture a handwriting sample. The app analyzes the image using the multimodal AI path when available.

### Attention

Learners tap target symbols among distractors.

### Executive Function

Learners sort items into the correct category.

### Inference

Learners read a short story and answer based on the implied meaning.

### Emotional Check-In

Learners answer a short scenario-based task that helps capture readiness and task engagement.

## Reports

Reports include:

- overall accuracy
- screening level
- module-level review
- AI insight
- recommendation
- action plan
- export options

## AI model behavior

The app uses local Gemma 3n on supported devices. If the model is not loaded, the app falls back to structured screening logic instead of crashing.

On unsupported platforms such as web, the app uses fallback analysis rather than local Gemma execution.

## Supported platforms

- Android
- Windows
- macOS
- Linux
- Web for UI preview and fallback behavior only

## Notes

- This app is a screening tool, not a diagnostic tool.
- Results should be reviewed with professional judgment.
- The best experience is on a physical mobile device.

## Development

For setup and run instructions, see [docs/SETUP_AND_RUN.md](docs/SETUP_AND_RUN.md).

