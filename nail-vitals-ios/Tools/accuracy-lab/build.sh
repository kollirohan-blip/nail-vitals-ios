#!/bin/bash
# Builds accuracy-lab with the app's own measurement code.
set -e
cd "$(dirname "$0")"
D=../../NailVitals/NailVitals/NailVitals/Detection
swiftc -O $D/{DetectedSilhouette,AngleAnalyzer,HandPoseDetector,FingerMaskSegmenter,FingerSigns,ClubbingAssessment,OutlineFingerFinder,HumanLabel,NailColor,EdgeSharpness,BackgroundContrast,FingerIdentity,ReadingQuality,PublishedNorms,SchamrothWindow,CuticleCheck}.swift $(ls $D/ProfileAngle.swift 2>/dev/null) main.swift -o accuracy-lab
