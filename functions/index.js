const functions = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();

exports.sendSOSNotification = functions.firestore
  .document("emergencies/{emergencyId}")
  .onCreate(async (snap, context) => {
    const emergency = snap.data();
    const emergencyId = context.params.emergencyId;

    console.log("New SOS emergency:", emergencyId);

    try {
      const usersSnapshot = await admin
        .firestore()
        .collection("users")
        .where("role", "in", ["volunteer", "ambulance", "hospital"])
        .where("isActive", "==", true)
        .get();

      if (usersSnapshot.empty) {
        console.log("No responders found");
        return null;
      }

      const notifications = [];

      usersSnapshot.forEach((doc) => {
        const user = doc.data();
        if (user.fcmToken && user.fcmToken !== "") {
          const message = {
            token: user.fcmToken,
            notification: {
              title: `🚨 SOS ALERT - ${emergency.emergencyType}`,
              body: `${emergency.victimName} needs help! Tap to respond.`,
            },
            android: {
              priority: "high",
              notification: {
                sound: "default",
                priority: "max",
                channelId: "sos_channel",
              },
            },
            data: {
              emergencyId: emergencyId,
              type: "SOS_ALERT",
              victimName: emergency.victimName || "",
              emergencyType: emergency.emergencyType || "",
              address: emergency.address || "Location shared",
            },
          };
          notifications.push(
            admin.messaging().send(message)
              .then(() => console.log("Sent to:", user.fcmToken))
              .catch((err) => console.log("Failed:", err.message))
          );
        }
      });

      if (notifications.length === 0) {
        console.log("No FCM tokens found");
        return null;
      }

      await Promise.all(notifications);
      console.log(`Sent ${notifications.length} notifications`);
      return null;

    } catch (error) {
      console.error("Error:", error);
      return null;
    }
  });

exports.notifyVictimAccepted = functions.firestore
  .document("emergencies/{emergencyId}")
  .onUpdate(async (change, context) => {
    const before = change.before.data();
    const after = change.after.data();

    if (before.status !== "accepted" && after.status === "accepted") {
      try {
        const victimDoc = await admin
          .firestore()
          .collection("users")
          .doc(after.victimId)
          .get();

        const victim = victimDoc.data();
        if (victim && victim.fcmToken) {
          await admin.messaging().send({
            token: victim.fcmToken,
            notification: {
              title: "✅ Help is on the way!",
              body: `${after.acceptedResponderName} is coming to help you!`,
            },
            android: {
              priority: "high",
              notification: {
                sound: "default",
                channelId: "sos_channel",
              },
            },
            data: {
              type: "HELP_ACCEPTED",
              emergencyId: context.params.emergencyId,
            },
          });
          console.log("Victim notified!");
        }
      } catch (error) {
        console.error("Error notifying victim:", error);
      }
    }
    return null;
  });