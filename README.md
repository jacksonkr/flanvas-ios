# Flanvas for iOS

Play animations made in [Flanvas Studio](https://jacksonkr.github.io/flanvas-studio/) inside an iOS app, and control them from Swift or Objective-C: jump to labels, start and stop any symbol, move and fade things, and hear back from the movie's scripts.

Make the animation in Flanvas Studio (by hand, or have an AI assistant draft it with **Create with AI** and finish it by hand), choose **File > Export for apps**, and add the file to your app target. It's one self-contained HTML file that plays offline in a `WKWebView`.

## SwiftUI

```swift
import Flanvas

struct IntroScreen: View {
    @StateObject private var intro = FlanvasController(resource: "intro.app")   // intro.app.html in the bundle

    var body: some View {
        VStack {
            FlanvasMovie(intro)
            Button("Again") { intro.view.gotoAndPlay("start") }
        }
        .onChange(of: intro.lastEvent?.name) { name in
            if name == "finished" { /* the movie ran movie.emit('finished') */ }
        }
    }
}
```

## UIKit

```swift
let movie = FlanvasView()
movie.loadResource("intro.app")

movie.gotoAndPlay("start")                    // a frame label (or a frame number, from 1)
movie.stop("car.frontWheel")                  // instances by instance name, dotted from the main timeline
movie.set("car", ["x": 200, "alpha": 0.5])
movie.get("car", "x") { value, error in print("car is at", value ?? "?") }
movie.call("star", "gotoAndStop", [3])

movie.on("finished") { name, data in self.showNextScreen() }   // a frame script ran movie.emit('finished', data)
movie.onReady = { info in /* size, frames, labels, named instances */ }
```

Commands sent before the movie has loaded are queued and run when it's ready. Callbacks run on the main thread. Set `isTransparent = true` to show your views behind the movie instead of its background color.

## Objective-C

```objc
@import Flanvas;

FlanvasView *movie = [[FlanvasView alloc] init];
[movie loadResource:@"intro.app" bundle:NSBundle.mainBundle];
[movie gotoAndPlay:@"start" path:@""];
[movie set:@"car" properties:@{ @"x": @200 }];
[movie on:@"finished" handler:^(NSString *name, id data) { /* … */ }];
```

### Talking to the app from the movie

In a Flanvas Studio frame script:

```js
movie.emit('finished', { score: 3 });          // arrives in movie.on("finished") in the app
movie.on('reset', () => this.gotoAndPlay(1));  // the app calls movie.emit("reset")
```

## Install

Swift Package Manager: in Xcode, File > Add Package Dependencies… and enter `https://github.com/jacksonkr/flanvas-ios`. Or in `Package.swift`:

```swift
.package(url: "https://github.com/jacksonkr/flanvas-ios", branch: "main")
```

Requires iOS 14 or macOS 12.

## How it works

`FlanvasView` wraps a `WKWebView`. The exported page runs the [Flanvas](https://github.com/jacksonkr/Flanvas) player and its control API (`src/control.js`); commands go in through `evaluateJavaScript` and events come back through a script message handler. The Android version is [flanvas-android](https://github.com/jacksonkr/flanvas-android).

The tests (`swift test`, run on GitHub's macOS machines) load a real exported movie in a web view, drive it, and check its events arrive.

## License

MIT
