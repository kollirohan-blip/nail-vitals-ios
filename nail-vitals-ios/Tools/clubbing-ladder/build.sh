#!/bin/bash
# Builds clubbing-ladder with the app's own measurement code.
set -e
cd "$(dirname "$0")"
D=../../NailVitals/NailVitals/NailVitals/Detection
swiftc -O $D/{DetectedSilhouette,AngleAnalyzer,HandPoseDetector,FingerMaskSegmenter,FingerSigns,ClubbingAssessment,OutlineFingerFinder,HumanLabel,NailColor,EdgeSharpness,BackgroundContrast,FingerIdentity,ReadingQuality,PublishedNorms,SchamrothWindow,CuticleCheck}.swift main.swift -o clubbing-ladder
