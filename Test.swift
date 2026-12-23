import Foundation
@main struct Test {
 static func main() throws {
    var r = Records()
    precondition(r.levels.allSatisfy{$0 == nil})
    r.entries.append(Entry(levels:[35,80,60,10],refill:[1]))
    r.profiles.append(Profile(name:"Foto",paper:"PhotopaperMatte",size:"w288h432"))
    let wireless = Profile(name:"Foto",paper:"Photographic",size:"4x6",gray:true,resolution:"High",wireless:true)
    r.profiles.append(wireless)
    let args = wireless.arguments("/tmp/test file.pdf",copies:2)
    precondition(args[1] == wifiQueue && args[3] == "2" && args.contains("ColorModel=Gray") && args.contains("MediaType=Photographic") && args.contains("PageSize=4x6") && args.contains("cupsPrintQuality=High"))
    precondition(!args.contains(queue) && args.last == "/tmp/test file.pdf")
    precondition(r.profiles[0].arguments("a",copies:1)[1] == queue)
    let f = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".json")
    try r.save(to:f)
    let b = try Records.read(f)
    precondition(b.levels == r.levels && b.profiles == r.profiles && b.entries[0].refill == [1])
    print(b.profiles[0].arguments("/tmp/test file.pdf",copies:2))
    try FileManager.default.removeItem(at:f)
    let s = Status.check()
    print(s.state,s.host,s.usb,s.jobs.count,s.wifiMessage,s.wifiJobs.count)
    if CommandLine.arguments.contains("--live") {
        guard s.wifiReady else {exit(1)}
        let options = run("/usr/bin/lpoptions",["-p",wifiQueue,"-l"])
        for key in Array(wifiSizes.keys) + Array(wifiPapers.keys) {
            precondition(options.text.replacingOccurrences(of:"*",with:"").split(whereSeparator:{$0.isWhitespace}).contains(Substring(key)),key)
        }
        print("Wi-Fi OK")
    }
 }
}
