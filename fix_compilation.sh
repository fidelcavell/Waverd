#!/bin/bash
set -e

# ProgressGraph
sed -i '' 's/parentSession: SpeechSession/parentSession: PresentationSession/g' PresentationCoach/Features/Progress/Components/ProgressGraph.swift

# HistoryProgressView
sed -i '' 's/masterSession: SpeechSession/masterSession: PresentationSession/g' PresentationCoach/Features/Progress/Views/HistoryProgressView.swift
sed -i '' 's/parentSession: SpeechSession/parentSession: PresentationSession/g' PresentationCoach/Features/Progress/Views/HistoryProgressView.swift
sed -i '' 's/@Query private var childSessions: \[SpeechSession\]//g' PresentationCoach/Features/Progress/Views/HistoryProgressView.swift
sed -i '' 's/self._childSessions = Query(filter: #Predicate<SpeechSession> { $0.parentID == masterID }, sort: \\SpeechSession.date)//g' PresentationCoach/Features/Progress/Views/HistoryProgressView.swift

# SectionDetailsView
sed -i '' 's/parentSession: SpeechSession/parentSession: PresentationSession/g' PresentationCoach/Features/Progress/Views/SectionDetailsView.swift

# SessionRow
sed -i '' 's/session: SpeechSession/session: SlideAttempt/g' PresentationCoach/Features/Session/Components/SessionRow.swift
sed -i '' 's/session.title/"Slide \(session.slideNumber)"/g' PresentationCoach/Features/Session/Components/SessionRow.swift
sed -i '' 's/session: SpeechSession\.dummyError/session: SlideAttempt(date: Date(), slideNumber: 1, duration: 10, transcript: "", fillerCount: 0, totalWords: 10, highlightedSegments: [], fillerEvents: [])/g' PresentationCoach/Features/Session/Components/SessionRow.swift

# FillerSummarySidePanelView
sed -i '' 's/session: SpeechSession/session: FullAttempt/g' PresentationCoach/Features/Session/Views/FillerSummarySidePanelView.swift

# FullPresentationTranscriptView
sed -i '' 's/BottomTranscriptView(session: SpeechSession(), hasPracticeButton: false)/BottomTranscriptView(session: FullAttempt(date: Date(), duration: 0, transcript: "", fillerCount: 0, totalWords: 0, highlightedSegments: [], fillerEvents: []), hasPracticeButton: false)/g' PresentationCoach/Features/Session/Views/FullPresentationTranscriptView.swift

# SlideTranscriptView
sed -i '' 's/parentSession: SpeechSession/parentSession: FullAttempt/g' PresentationCoach/Features/Session/Views/SlideTranscriptView.swift
sed -i '' 's/selectedSession: SpeechSession/selectedSession: SlideAttempt/g' PresentationCoach/Features/Session/Views/SlideTranscriptView.swift
sed -i '' 's/@Query private var siblingSessions: \[SpeechSession\]//g' PresentationCoach/Features/Session/Views/SlideTranscriptView.swift
sed -i '' 's/self._siblingSessions = Query(/var siblingSessions = parentSession.slideAttempts/g' PresentationCoach/Features/Session/Views/SlideTranscriptView.swift
sed -i '' 's/filter: #Predicate<SpeechSession> { $0.parentID == parentID && $0.kind != "master" },//g' PresentationCoach/Features/Session/Views/SlideTranscriptView.swift
sed -i '' 's/sort: \\SpeechSession.slideNumber//g' PresentationCoach/Features/Session/Views/SlideTranscriptView.swift
sed -i '' 's/)//g' PresentationCoach/Features/Session/Views/SlideTranscriptView.swift
sed -i '' 's/nextSlideSession: SpeechSession/nextSlideSession: SlideAttempt/g' PresentationCoach/Features/Session/Views/SlideTranscriptView.swift
sed -i '' 's/for session: SpeechSession/for session: SlideAttempt/g' PresentationCoach/Features/Session/Views/SlideTranscriptView.swift

# AudioPlaybackView
sed -i '' 's/session: SpeechSession/fullAttempt: FullAttempt/g' PresentationCoach/Shared/Components/AudioPlaybackView.swift
sed -i '' 's/topicSession: \[SpeechSession\]/slideAttempts: \[SlideAttempt\]/g' PresentationCoach/Shared/Components/AudioPlaybackView.swift
sed -i '' 's/session: SpeechSession()/fullAttempt: FullAttempt(date: Date(), duration: 0, transcript: "", fillerCount: 0, totalWords: 0, highlightedSegments: [], fillerEvents: [])/g' PresentationCoach/Shared/Components/AudioPlaybackView.swift
sed -i '' 's/topicSession: \[SpeechSession.dummyError\]/slideAttempts: \[\]/g' PresentationCoach/Shared/Components/AudioPlaybackView.swift
sed -i '' 's/session.duration/fullAttempt.duration/g' PresentationCoach/Shared/Components/AudioPlaybackView.swift
sed -i '' 's/session.date/fullAttempt.date/g' PresentationCoach/Shared/Components/AudioPlaybackView.swift
sed -i '' 's/session.title/"Presentation"/g' PresentationCoach/Shared/Components/AudioPlaybackView.swift
sed -i '' 's/session.fillerCount/fullAttempt.fillerCount/g' PresentationCoach/Shared/Components/AudioPlaybackView.swift
sed -i '' 's/session.audioFileURL/fullAttempt.audioFileURL/g' PresentationCoach/Shared/Components/AudioPlaybackView.swift
sed -i '' 's/topicSession/slideAttempts/g' PresentationCoach/Shared/Components/AudioPlaybackView.swift

# AudioTrackView
sed -i '' 's/topicSession: \[SpeechSession\]/slideAttempts: \[SlideAttempt\]/g' PresentationCoach/Shared/Components/AudioTrackView.swift
sed -i '' 's/topicSession: \[SpeechSession.dummyError\]/slideAttempts: \[\]/g' PresentationCoach/Shared/Components/AudioTrackView.swift
sed -i '' 's/topicSession/slideAttempts/g' PresentationCoach/Shared/Components/AudioTrackView.swift

# BottomTranscriptView
sed -i '' 's/session: SpeechSession/session: FullAttempt/g' PresentationCoach/Shared/Components/BottomTranscriptView.swift
sed -i '' 's/session: SpeechSession.dummyError,/session: FullAttempt(date: Date(), duration: 0, transcript: "", fillerCount: 0, totalWords: 0, highlightedSegments: [], fillerEvents: []),/g' PresentationCoach/Shared/Components/BottomTranscriptView.swift

# TranscriptCard
sed -i '' 's/session: SpeechSession?/session: SlideAttempt?/g' PresentationCoach/Shared/Components/TranscriptCard.swift
sed -i '' 's/for session: SpeechSession/for session: SlideAttempt/g' PresentationCoach/Shared/Components/TranscriptCard.swift

echo "Done modifying swift files"
