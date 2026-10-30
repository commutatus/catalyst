import { createConsumer } from "@rails/actioncable";

let consumer;

export default function getConsumer() {
  return (consumer ||= createConsumer());
}
